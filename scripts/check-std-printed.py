#!/usr/bin/env python3
"""Print the C of every function of std that a program can name, for the targets this machine is not.

`check-std-targets.sh` evaluates std's platform modules for the other targets, and prints only what an empty `main` reaches.
A body that no test calls there is first printed on a user's machine. This makes programs that name each function and each
method of std as a value, so the compiler prints all of them.

Usage, from the repository root:
  python3 -I scripts/check-std-printed.py --yo <binary> [--doc doc.json] [--target T]... [--jobs N] [--out dir] [module ...]

--doc: the output of `yo doc ./std -f json`; made when it is not given (about a minute).
A function with a type parameter, a compile-time parameter or an `Impl(...)` parameter has no value of its own. One that takes
a path (`P <: ToPath`) is called with a string instead; the last line counts the others. The C files stay in --out, for a C
compiler of the target.
"""
import argparse, collections, json, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

TARGETS = ["x86_64-pc-windows-msvc", "aarch64-apple-darwin", "wasm32-wasip1", "wasm32-unknown-emscripten"]
# What build files call: it runs at compile time only.
COMPILE_TIME = {"build"}
# Declarations of C functions, which have no body, beside a few functions of std.
DECLARATIONS = re.compile(r"libc/|sys/externs$")
OPEN = re.compile(r"generic\(|Impl\(|comptime|: Type\b|\.\.\.")
# What the call of a function that takes a path gives for each parameter, by its type; the names are SETUP's.
VALUES = {
    "&P": '"x"', "&Q": '"x"', "&str": '"x"', "Io": "io", "&ArrayList(u8)": "&bytes", "&Path": "&path", "&mut Path": "&mut path",
    "&OpenMode": "&mode", "OpenOptions": "fs.OpenOptions.new()", "FilePermission": "fs.FilePermission.default()",
    "&WalkOptions": "&walk", "WatchOptions": "fs.WatchOptions.defaults()", "Command": 'command.Command.new("x")',
}
SETUP = """  bytes := array_list.ArrayList(u8).new();
  mut(path) := path_module.Path.new("x");
  mode := fs.OpenMode.Read;
  walk := fs.WalkOptions.defaults();
"""
IMPORTS = {"fs": "fs/index", "command": "process/command", "array_list": "collections/array-list", "path_module": "path"}


def expression(signature, name):
    """What prints the function: its name where it is a value, a call where it takes a path, else nothing."""
    parameters, _, result = signature.rpartition("->")
    parameters = parameters or signature
    if not OPEN.search(parameters):
        return "{module}." + name
    if "ToPath" not in parameters:
        return None
    parameters = re.sub(r"(generic|where)\((?:[^()]|\([^()]*\))*\)", "", parameters)
    types = [t.strip() for t in re.findall(r"\w+ : ((?:&mut )?&?\w+(?:\(\w+\))?)", parameters)]
    call = "{module}." + name + "(" + ", ".join(VALUES[t] for t in types) + ")"
    return f"io.await({call})" if result.strip().startswith("Impl(Future(") else call


ap = argparse.ArgumentParser()
ap.add_argument("--yo", default="yo")
ap.add_argument("--doc")
ap.add_argument("--target", action="append")
ap.add_argument("--jobs", type=int, default=4)
ap.add_argument("--out")
ap.add_argument("--group", type=int, default=24, help="modules in one program")
ap.add_argument("modules", nargs="*")
a = ap.parse_args()
out = a.out or tempfile.mkdtemp(prefix="std-printed-")
os.makedirs(out, exist_ok=True)
if not a.doc:
    a.doc = f"{out}/doc/doc.json"
    subprocess.run([a.yo, "doc", "./std", "-f", "json", "-o", f"{out}/doc", "--std-path", "./std"], check=True, stdout=subprocess.DEVNULL)

unnamed = collections.Counter()
known = {}  # (module, expression) -> why the compiler refused it, for the first target that named it
wanted = {}  # module -> the expressions that name its functions
for m in json.load(open(a.doc))["modules"]:
    if m["path"] in COMPILE_TIME or (a.modules and m["path"] not in a.modules):
        continue
    names = []
    source = open(f"std/{m['path']}.yo").read() if DECLARATIONS.match(m["path"]) else None
    for f in m["functions"]:
        if f["name"].startswith("_"):
            continue  # private: an exported function reaches it
        if source and not re.search(rf"^{f['name']} ::", source, re.M):
            continue
        if e := expression(f["signature"], f["name"]):
            names.append(e)
        else:
            unnamed["functions"] += 1
    for t in m["types"]:
        for f in t.get("methods", []):
            # A destructor is no value (E0915); a value of the type prints it.
            if f["name"].startswith("_") or t["name"].startswith("_") or f["name"] == "drop":
                continue
            if "(" not in t["signature"] and (e := expression(f["signature"], f"{t['name']}.{f['name']}")):
                names.append(e)
            else:
                unnamed["methods"] += 1
    if names:
        wanted[m["path"]] = list(dict.fromkeys(names))


def compile_(modules, target):
    """One program for `modules`. A name that the compiler refuses is taken out, one error at a time; a group that fails
    elsewhere is tried module by module."""
    names = [(i, m, n) for i, m in enumerate(modules) for n in wanted[m]]
    refused = [(m, n, known[m, n]) for _, m, n in names if (m, n) in known]
    names = [x for x in names if x[1:] not in known]
    stem = f"{out}/{modules[0].replace('/', '-')}{f'-and-{len(modules) - 1}' if len(modules) > 1 else ''}.{target}"
    while True:
        calls = any("(" in n for _, _, n in names)
        head = [f'm{i} :: import("std/{m}");\n' for i, m in enumerate(modules)]
        head += [f'{n} :: import("std/{m}");\n' for n, m in IMPORTS.items() if calls]
        head.append("main :: (fn(io : Io) -> unit)({\n")
        head += SETUP.splitlines(True) if calls else []
        first = len(head) + 1
        with open(f"{stem}.yo", "w") as f:
            f.writelines(head)
            for k, (i, _, n) in enumerate(names):
                e = n.format(module=f"m{i}")
                f.write(f"  {{ _ := {e}; }};\n" if "(" in n else f"  v{k} := {e}; v{k};\n")
            f.write("});\nexport(main);\n")
        env = dict(os.environ, YO_EMIT_REPORT="1", YO_MAIN_STACK_MB="4096")
        cmd = [a.yo, "compile", f"{stem}.yo", "--std-path", "./std", "--target", target, "--backend", "c", "--skip-c-compiler", "--emit-c-to", f"{stem}.c"]
        p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        with open(f"{stem}.log", "w") as f:
            f.write(p.stdout)
        if p.returncode == 0:
            return [(modules, target, len(names), refused, None, p.stdout)]
        error = next((l for l in p.stdout.splitlines() if re.match(r"(yo: )?error", l)), f"rc {p.returncode}")
        rows = [int(n) for n in re.findall(re.escape(os.path.basename(stem)) + r"\.yo:(\d+):", p.stdout)]
        rows = [n for n in rows if first <= n < first + len(names)]
        if rows:
            _, module, name = names.pop(rows[0] - first)
            known[module, name] = error
            refused.append((module, name, error))
        elif len(modules) > 1:
            return [r for m in modules for r in compile_([m], target)]
        else:
            return [(modules, target, len(names), refused, error, p.stdout)]


paths = list(wanted)
jobs = [(paths[i : i + a.group], t) for t in (a.target or TARGETS) for i in range(0, len(paths), a.group)]
with ThreadPoolExecutor(a.jobs) as pool:
    results = [r for rs in pool.map(lambda j: compile_(*j), jobs) for r in rs]

bad = 0
for target in a.target or TARGETS:
    rows = [r for r in results if r[1] == target]
    printed = total = 0
    print(f"== {target}")
    for modules, _, _, refused, error, log in rows:
        for line in log.splitlines():
            if n := re.search(r"yir: printed (\d+) of (\d+)", line):
                printed, total = printed + int(n[1]), total + int(n[2])
            elif "yir: left" in line:
                bad += 1
                print(f"  LEFT {line.strip()}")
        if error:
            bad += 1
            print(f"  FAIL {modules[0]}: {error}")
        for module, name, why in refused:
            print(f"  not named: {module} {name.replace('{module}.', '')}: {why[:150]}")
    print(f"  {len(rows)} programs, {sum(r[2] for r in rows)} functions named, {printed} of {total} bodies printed")
print(f"without a value of their own: {dict(unnamed)}; C files: {out}")
sys.exit(bad > 0)
