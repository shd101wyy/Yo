#!/usr/bin/env python3
"""check-watch-rounds.py <yo> <std> <project> <checked> [edits] [seed]

Random edits in a copy of <project>. After each one, the round of
`yo check <checked> --watch` must report the errors that a whole check of the
edited files reports; then the edit is taken back, and the round must report
what the first check reported. Exit code 1 when a round differs.

A whole check runs once per edit, so the time is that of `yo check <checked>`
times the number of edits. By hand: no CI job runs it.
"""
import os, random, re, shutil, subprocess, sys, tempfile, time

if len(sys.argv) < 5:
    sys.exit(__doc__)
yo, std, project, checked = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3], sys.argv[4]
edits = int(sys.argv[5]) if len(sys.argv) > 5 else 12
seed = int(sys.argv[6]) if len(sys.argv) > 6 else 1
rng = random.Random(seed)
root = tempfile.mkdtemp(prefix="yo-watch-rounds-")
shutil.copytree(project, f"{root}/p", ignore=shutil.ignore_patterns(".git", "yo-out"))
os.chdir(f"{root}/p")
top = checked if os.path.isdir(checked) else os.path.dirname(checked) or "."
files = sorted(os.path.join(d, f) for d, _, fs in os.walk(top) for f in fs if f.endswith(".yo"))
# YO_DEBUG_P3DIFF: a round says how it checked the edited module.
env = dict(os.environ, NO_COLOR="1", YO_DEBUG_P3DIFF="1", YO_MAIN_STACK_MB=os.environ.get("YO_MAIN_STACK_MB", "4096"))
log = open(f"{root}/watch.log", "w+")
watch = subprocess.Popen([yo, "check", checked, "--watch", "--std-path", std], stdout=log, stderr=subprocess.STDOUT, env=env)


def text():
    return open(f"{root}/watch.log", errors="replace").read()


def wait(start, pattern, limit=3600):
    """What the watch printed from `start` on, once `pattern` is in it."""
    end = time.time() + limit
    while time.time() < end:
        if re.search(pattern, text()[start:]):
            time.sleep(0.3)
            return text()[start:]
        if watch.poll() is not None:
            sys.exit(f"the watch ended with {watch.returncode}:\n{text()[start:][-2000:]}")
        time.sleep(0.2)
    watch.kill()
    sys.exit(f"no round in {limit} s:\n{text()[start:][-2000:]}")


def errors(output):
    """The errors in `output`, each with its place."""
    found, lines = set(), output.split("\n")
    for i, line in enumerate(lines):
        if re.match(r"(error|yo: error)", line) and not line.startswith("yo: error: check"):
            place = next((x.strip() for x in lines[i + 1 : i + 4] if "-->" in x), "")
            found.add((line, place.replace(f"{root}/p/", "").replace("--> ./", "--> ")))
    return found


def whole_check():
    done = subprocess.run([yo, "check", checked, "--std-path", std], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    return errors(done.stdout.decode(errors="replace"))


def edit(source):
    """`source` with one line changed, and what was done; None when nothing fits."""
    lines = source.split("\n")
    body = [i for i, l in enumerate(lines) if l.startswith("  ") and not l.strip().startswith("//")]
    has = lambda pattern, among: [i for i in among if re.search(pattern, lines[i])]
    every = range(len(lines))
    kind, places, change = rng.choice(
        [
            ("a literal", has(r"usize\(\d+\)", body), lambda l: re.sub(r"usize\((\d+)\)", lambda m: f"usize({int(m[1]) + 1})", l, count=1)),
            ("a statement more", [i for i in every if "::" in lines[i] and lines[i].endswith("({")], lambda l: l + "\n  _more := i32(1);"),
            ("a line less", body, None),
            ("== to !=", has(r" == ", body), lambda l: l.replace(" == ", " != ", 1)),
            ("usize to u32", has(r"\busize\b", every), lambda l: re.sub(r"\busize\b", "u32", l, count=1)),
            ("a method nobody has", has(r"\.\w+\(", body), lambda l: re.sub(r"\.(\w+)\(", r".\1_zz(", l, count=1)),
            ("a parameter more", has(r"^\w+ :: \(fn\(", every), lambda l: l.replace("(fn(", "(fn(zz : i32, ", 1).replace(", )", ")")),
        ]
    )
    if not places:
        return None
    at = rng.choice(places)
    note = f"{kind}, line {at + 1}: {lines[at].strip()[:70]}"
    if change is None:
        del lines[at]
    else:
        lines[at] = change(lines[at])
    return note, "\n".join(lines)


first = errors(wait(0, r"watch: watching"))
print(f"{len(files)} files, {len(first)} errors before any edit; {root}", flush=True)
wrong = done = 0
while done < edits:
    path = rng.choice(files)
    source = open(path).read()
    made = edit(source)
    if made is None or made[1] == source:
        continue
    done += 1
    for step, content in (("edit", made[1]), ("back", source)):
        start = len(text())
        time.sleep(1.1)  # the watch sees a change by its time stamp
        with open(path, "w") as out:
            out.write(content)
        output = wait(start, r"watch: revalidated")
        got, want = errors(output), whole_check() if step == "edit" else first
        # A round goes on where a whole check stops at a file's first error.
        same = got == want if step == "back" else bool(got) == bool(want) and got <= want
        print("ok   " if same else "WRONG", done, step, path, made[0], f"({len(got)} errors, a whole check {len(want)})", flush=True)
        if not same:
            wrong += 1
            for e in sorted(got - want)[:4]:
                print("    only the round:", *e)
            for e in sorted(want - got)[:4]:
                print("    only the whole check:", *e)
watch.kill()
print(f"seed {seed}: {done} edits, {wrong} rounds differ")
if not wrong:
    shutil.rmtree(root)
sys.exit(1 if wrong else 0)
