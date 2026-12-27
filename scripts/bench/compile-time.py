#!/usr/bin/env python3
"""How long `yo` takes to build a program, beside rustc and zig on the same machine
(plans/backlog/COMPILE_TIME.md section 9). It reports and gates nothing.

  python3 -I scripts/bench/compile-time.py [--yo YO] [--std DIR] [--runs N] [--json FILE] [program...]

The programs are tests/bench/compile-time/{empty,println,collections}.{yo,rs,zig}; each
prints the same in every language. Steps: `check` (no code), `debug` and `release` (a
whole build into an empty directory) and, for collections as a project of `yo build` and
`cargo build`: `clean`, `nothing changed`, and `edit`, a string changed in `main`.

Printed for each: the median wall time and CPU time of N runs, the bytes in the output
directory, and yo / rustc of the same run. Compare the ratio between two runs of this script and not
the seconds. A compiler that is not installed is left out; zig's global cache is warm.
"""

import argparse
import json
import os
import resource
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROGRAMS = ROOT / "tests/bench/compile-time"


def run(cmd, cwd):
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    start = time.monotonic()
    done = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    wall = time.monotonic() - start
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    if done.returncode != 0:
        sys.exit(f"failed: {' '.join(map(str, cmd))}\n{done.stdout.decode(errors='replace')[-3000:]}")
    return wall, after.ru_utime + after.ru_stime - before.ru_utime - before.ru_stime


def size_of(directory):
    return sum(p.lstat().st_size for p in Path(directory).rglob("*") if not p.is_dir())


def single(args, program):
    """The commands of the steps that take one file: {step: {compiler: command}}."""
    yo_file, rs, zig = (str(PROGRAMS / f"{program}.{x}") for x in ("yo", "rs", "zig"))
    std = ["--std-path", args.std] if args.std else []
    return {
        "check": {
            "yo": [args.yo, "check", yo_file, *std],
            "rustc": ["rustc", "--emit=metadata", rs, "-o", "out.rmeta"],
            "zig": ["zig", "build-exe", zig, "-fno-emit-bin", "--cache-dir", "cache"],
        },
        "debug": {
            "yo": [args.yo, "compile", yo_file, "-o", "out", *std],
            "rustc": ["rustc", rs, "-o", "out"],
            "zig": ["zig", "build-exe", zig, "-femit-bin=out", "--cache-dir", "cache"],
        },
        "release": {
            "yo": [args.yo, "compile", yo_file, "--optimize", "2", "-o", "out", *std],
            "rustc": ["rustc", "-O", rs, "-o", "out"],
            "zig": ["zig", "build-exe", zig, "-OReleaseFast", "-femit-bin=out", "--cache-dir", "cache"],
        },
    }


def project(args, compiler, work):
    """Makes collections a project; its build command, its source and its output directory."""
    if compiler == "yo":
        subprocess.run([args.yo, "init", "demo"], cwd=work, check=True, stdout=subprocess.DEVNULL)
        std = ["--std-path", args.std] if args.std else []
        command, source, out = [args.yo, "build", *std], work / "demo/src/main.yo", work / "demo/yo-out"
        # The program alone, as cargo has it: no library and no tests.
        (work / "demo/build.yo").write_text(
            'build :: import("std/build");\n'
            'exe :: build.executable(.{ name : "demo", root : "./src/main.yo" });\n'
            'install :: build.step("install", "Build all artifacts");\n'
            "install.depend_on(exe);\n"
        )
        shutil.copy(PROGRAMS / "collections.yo", source)
    else:
        subprocess.run(["cargo", "init", "--quiet", "--vcs", "none", "demo"], cwd=work, check=True, stderr=subprocess.DEVNULL)
        command, source, out = ["cargo", "build", "--quiet"], work / "demo/src/main.rs", work / "demo/target"
        shutil.copy(PROGRAMS / "collections.rs", source)
    return command, source, out


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--yo", default="yo")
    p.add_argument("--std")
    p.add_argument("--runs", type=int, default=5)
    p.add_argument("--json")
    p.add_argument("programs", nargs="*", default=["empty", "println", "collections"])
    args = p.parse_args()
    args.yo = shutil.which(args.yo) or sys.exit(f"no {args.yo}")
    args.std = args.std and str(Path(args.std).resolve())
    rows = []

    def note(program, step, compiler, times, size):
        rows.append(
            {
                "program": program, "step": step, "compiler": compiler, "bytes": size,
                "wall": statistics.median(t[0] for t in times), "cpu": statistics.median(t[1] for t in times),
            }
        )

    for program in args.programs:
        for step, commands in single(args, program).items():
            for compiler, command in commands.items():
                if not shutil.which(command[0]):
                    continue
                times = []
                for _ in range(args.runs):
                    with tempfile.TemporaryDirectory() as work:
                        times.append(run(command, work))
                        size = size_of(work)
                note(program, step, compiler, times, size)
    if "collections" in args.programs:
        for compiler in ("yo", "rustc"):
            if compiler == "rustc" and not shutil.which("cargo"):
                continue
            steps = {"clean": [], "nothing changed": [], "edit": []}
            with tempfile.TemporaryDirectory() as work:
                command, source, out = project(args, compiler, Path(work))
                for i in range(args.runs):
                    shutil.rmtree(out, ignore_errors=True)
                    steps["clean"].append(run(command, source.parents[1]))
                    steps["nothing changed"].append(run(command, source.parents[1]))
                    text = source.read_text()
                    source.write_text(text.replace("of them different", f"of them different ({i})"))
                    steps["edit"].append(run(command, source.parents[1]))
                    source.write_text(text)
                size = size_of(out)
            for step, times in steps.items():
                note("project", step, compiler, times, size)

    load = os.getloadavg()[0]
    print(f"{args.runs} runs, load {load:.0f} on {os.cpu_count()} threads")
    print(f"{'program':<12} {'step':<16} {'compiler':<8} {'wall s':>8} {'cpu s':>8} {'MB':>8} {'yo/rustc':>9}")
    wall = {(r["program"], r["step"], r["compiler"]): r["wall"] for r in rows}
    for r in rows:
        rust = wall.get((r["program"], r["step"], "rustc"))
        ratio = f"{r['wall'] / rust:9.1f}" if r["compiler"] == "yo" and rust else ""
        print(f"{r['program']:<12} {r['step']:<16} {r['compiler']:<8} {r['wall']:8.2f} {r['cpu']:8.2f} {r['bytes'] / 1e6:8.1f} {ratio}")
    if args.json:
        with open(args.json, "a") as f:
            for r in rows:
                f.write(json.dumps({**r, "load": load, "runs": args.runs}) + "\n")


main()
