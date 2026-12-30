#!/usr/bin/env python3
"""A build after an edit is the build of the edited tree (plans/backlog/COMPILE_TIME.md section 5.7).

One `yo build --watch` goes through a list of trees. After each one a new process builds the same tree
from nothing, and the two must agree on the C, byte for byte, on success or failure, and on every message in
its order.

  python3 -I scripts/bootstrap/rebuild_gate.py <yo> [case ...]
      The written cases, tests/rebuild/<case>/{0,1,2,...}: each a whole project. Without names, all of them.
      <case>/fails names the steps whose clean build has to fail; every other one has to succeed.
  python3 -I scripts/bootstrap/rebuild_gate.py <yo> --commits <from>..<to> [--root src/main.yo] [--part 1/4]
      The first-parent commits of this repository in that range that change the compiler or std; --part takes
      one consecutive piece, so that several processes share the range.

  python3 -I scripts/bootstrap/rebuild_gate.py <yo> --counts [case ...]
      The sizes of the compiler's registries, for a <yo> made with registry_counts.py: one watch goes from tree 0 to
      each other tree and back. At tree 0 every variable of class `state` has as many entries as the time before,
      unless src/module-variables.tsv says why they stay. No clean build runs.

--image <file> gives the watch an image of std (`yo __std-image <file> compile ...`), and the clean builds none.
--keep leaves the working directory. --only-c leaves the messages out, to look at the C alone.

The cases run in the order of their names; the first is the one whose C once did not compile.
The C compiler is a stand-in that makes an empty program: what clang does with equal C is not the question.
"""
import argparse, difflib, os, pathlib, re, shutil, signal, subprocess, sys, tempfile, threading, time, tty

ROOT = pathlib.Path(__file__).resolve().parents[2]
BUILD = 'build :: import("std/build");\nexe :: build.executable(.{ name : "app", root : "./%s", emit_c_to : "out.c" });\n' \
        'install :: build.step("install", "Build all artifacts");\ninstall.depend_on(exe);\n'
# What a clean build has no counterpart of, and what differs by nature.
NOISE = re.compile(r'^(profile: |image: |build: watching |build: \d+ file\(s\) changed|warning: _FORTIFY_SOURCE)')
# How a command and a round of the watch begin the line that says the build failed.
FAILED = re.compile(r'^(yo: error: |build: FAILED — )')
TIMES = re.compile(r'\b\d+(\.\d+)? ?(ms|s)\b')
# A compile inside the watch is no process and has no exit code of its own.
EXIT = re.compile(r'\(exit -?\d+\)')


def written(case):
    for step in sorted((p for p in case.iterdir() if p.is_dir()), key=lambda p: int(p.name)):
        yield step.name, {str(f.relative_to(step)): f.read_bytes() for f in step.rglob('*') if f.is_file()}


def committed(rng, root, part):
    paths = ['src', 'std', 'vendor', 'yo.toml', 'yo.lock', 'unsafe-baseline.tsv', 'spec-baseline.tsv']
    git = lambda *a: subprocess.run(['git', '-C', str(ROOT), *a], check=True, capture_output=True).stdout
    commits = git('rev-list', '--reverse', '--first-parent', rng, '--', 'src', 'std').decode().split()
    k, n = part
    each = (len(commits) + n - 1) // n
    # A piece starts at the last commit of the one before it, so no step between two pieces is left out.
    commits = commits[max(0, (k - 1) * each - 1):k * each]
    blobs = {}
    for c in commits:
        tree = {}
        for line in git('ls-tree', '-r', c, '--', *paths).decode().splitlines():
            meta, name = line.split('\t', 1)
            mode, kind, sha = meta.split()
            if kind == 'blob' and mode != '120000':
                if sha not in blobs:
                    blobs[sha] = git('cat-file', 'blob', sha)
                tree[name] = blobs[sha]
        tree['build.yo'] = (BUILD % root).encode()
        yield c[:10], tree


class Build:
    """A running build. stdout is a terminal, so that each line comes when it is written; the two streams are
    read by a thread each and compared apart. A round of the watch ends with a `profile: watch round` line."""

    def __init__(self, argv, cwd, env):
        ours, theirs = os.openpty()
        tty.setraw(theirs)
        self.p = subprocess.Popen(argv, cwd=cwd, env=env, stdin=subprocess.DEVNULL, stdout=theirs, stderr=subprocess.PIPE, start_new_session=True)
        os.close(theirs)
        self.lines, self.rounds = ([], []), 0
        self.readers = [threading.Thread(target=self._read, args=a, daemon=True) for a in ((os.fdopen(ours, 'rb'), 0), (self.p.stderr, 1))]
        for r in self.readers:
            r.start()

    def _read(self, stream, k):
        try:
            for raw in stream:
                line = raw.decode(errors='replace').rstrip('\n')
                self.lines[k].append(line)
                self.rounds += line.startswith('profile: watch round ')
        except OSError:
            pass    # a terminal whose other end is closed

    def finish(self):
        self.p.wait()
        for r in self.readers:
            r.join()
        return self.lines

    def round(self, n, limit):
        end = time.time() + limit
        while self.rounds < n:
            if self.p.poll() is not None:
                return f'the watch ended with {self.p.returncode}'
            if time.time() > end:
                return f'no end of round {n} within {limit} s'
            time.sleep(0.05)
        time.sleep(0.2)
        return None

    def take(self):
        got, self.lines = self.lines, ([], [])
        return got

    def stop(self):
        if self.p.poll() is None:
            os.killpg(self.p.pid, signal.SIGKILL)
        self.p.wait()


def put(tree, before, where):
    for name in before.keys() - tree.keys():
        (where / name).unlink()
    for name, data in tree.items():
        if before.get(name) != data:
            (where / name).parent.mkdir(parents=True, exist_ok=True)
            (where / name).write_bytes(data)


def read(where):
    """The C of every artifact, one after the other, or None when no artifact has made any."""
    made = sorted(where.glob('out*.c'))
    return b''.join(b'// ' + f.name.encode() + b'\n' + f.read_bytes() for f in made) if made else None


def forget(where):
    for f in where.glob('out*.c'):
        f.unlink()


def messages(lines, where):
    text = [FAILED.sub('failed: ', EXIT.sub('(exit)', TIMES.sub('<time>', l.replace(str(where), '<dir>')))) for l in lines if not NOISE.match(l)]
    return [l for l in text if l.strip()]


def run(yo, name, trees, opts, fails=None):
    work = pathlib.Path(tempfile.mkdtemp(prefix='rebuild-gate.'))
    warm, clean, tools = work / 'warm', work / 'cold', work / 'bin'
    for d in (warm, clean, tools):
        d.mkdir()
    real = shutil.which('clang') or shutil.which('cc')
    stand_in = tools / 'clang'
    # A link makes the program; the questions of a build go to the real compiler.
    stand_in.write_text('#!/bin/sh\nout=; prev=; for a in "$@"; do [ "$prev" = -o ] && out=$a; prev=$a; done\n'
                        'case " $* " in *" --version "*|*" -E "*|*" -M "*|*" -print-"*) exec "%s" "$@" ;; esac\n'
                        '[ -n "$out" ] && { printf "#!/bin/sh\\n" > "$out"; chmod +x "$out"; }; exit 0\n' % real)
    stand_in.chmod(0o755)
    env = {k: v for k, v in os.environ.items() if not k.startswith('YO_') or k in ('YO_MAIN_STACK_MB', 'YO_CACHE_DIR')}
    env.update(PATH=f'{tools}:{env["PATH"]}', YO_BUILD_NO_CACHE='1', NO_COLOR='1', YO_NO_UPDATE_CHECK='1')
    ours = dict(env, YO_IMAGE=opts.image, YO_IMAGE_VERBOSE='1') if opts.image else env
    env['YO_IMAGE'] = 'off'
    failed, watch, before, used = [], None, {}, False
    try:
        for i, (step, tree) in enumerate(trees):
            std = ['--std-path', './std' if 'std/prelude.yo' in tree else str(ROOT / 'std')]
            same = i > 0 and {k for k in tree.keys() | before.keys() if tree.get(k) != before.get(k)}
            put(tree, before, clean)
            if watch:
                os.kill(watch.p.pid, signal.SIGSTOP)
            put(tree, before, warm)
            started = time.time()
            if watch:
                forget(warm)
                os.kill(watch.p.pid, signal.SIGCONT)
                if same and not same & before.keys():
                    # A new file alone starts no round (BUILD_SYSTEM.md, Watch mode).
                    os.utime(warm / 'build.yo')
                if same:
                    rounds += 1
            else:
                forget(warm)
                watch, rounds = Build([yo, 'build', '--watch', '--poll-ms', '100', '--profile', '--cc', 'clang', *std], warm, ours), 1
            trouble = watch.round(rounds, opts.limit)
            took, lines = time.time() - started, watch.take()
            used |= any(l == 'image: used' for l in lines[1])
            shutil.rmtree(clean / 'yo-out', ignore_errors=True)
            forget(clean)
            started = time.time()
            c = Build([yo, 'build', '--cc', 'clang', *std], clean, env)
            said = c.finish()
            cold = time.time() - started
            a, b = read(warm), read(clean)
            wrong = [trouble] if trouble else []
            # A compile for another target takes no image of this one.
            if b'target :' not in tree.get('build.yo', b''):
                wrong += [l for l in lines[1] if l.startswith('image: ') and l != 'image: used' and not l.startswith('image: module ')]
            if fails is not None and (c.p.returncode != 0) != (step in fails):
                wrong.append('the case is wrong: its clean build ' + ('succeeds and is named in `fails`' if step in fails else 'fails and is not named in `fails`'))
            if (a is None) != (b is None):
                wrong.append(f'the clean build {"made C and the watch none" if a is None else "made no C and the watch did"}')
            elif a != b:
                d = [l for l in difflib.unified_diff(b.decode(errors='replace').split('\n'), a.decode(errors='replace').split('\n'), 'clean', 'watch', lineterm='', n=0)]
                (work / f'{step}.clean.c').write_bytes(b); (work / f'{step}.watch.c').write_bytes(a)
                wrong.append(f'the C differs in {sum(l[:1] in "+-" for l in d) - 2} lines:\n' + '\n'.join('    ' + l[:200] for l in d[2:10]))
            # The files that the artifact depends on: a stamp that lacks one hides a later edit of it.
            # Only of what this step builds: the watch's directory keeps the artifacts of earlier steps.
            built = sorted(f.relative_to(clean) for f in clean.glob('yo-out/*/*/*.deps'))
            deps = [sorted(l.replace(str(d), '<dir>') for f in built if (d / f).exists() for l in (d / f).read_text().splitlines()) for d in (warm, clean)]
            if c.p.returncode == 0 and deps[0] != deps[1]:
                d = [l for l in difflib.unified_diff(deps[1], deps[0], 'clean', 'watch', lineterm='', n=0) if l[0] in '+-'][2:]
                wrong.append(f'the stamp names {len(deps[0])} files, a clean build\'s {len(deps[1])}:\n' + '\n'.join('    ' + l[:200] for l in d[:12]))
            for k, stream in enumerate(('stdout', 'stderr')):
                mine, theirs = messages(lines[k], warm), messages(said[k], clean)
                if not opts.only_c and mine != theirs:
                    d = list(difflib.unified_diff(theirs, mine, 'clean', 'watch', lineterm='', n=0))
                    wrong.append(f'{stream} differs:\n' + '\n'.join('    ' + l[:200] for l in d[2:14]))
            kind = 'first build' if rounds == 1 else f'{len(same)} files changed'
            print(f'{"FAIL" if wrong else "ok  "} {name} {step}: {kind}, rc {c.p.returncode}, watch {took:.1f} s, clean {cold:.1f} s', flush=True)
            for w in wrong:
                print('  ' + w, flush=True)
            failed += [f'{name} {step}'] if wrong else []
            before = tree
            if trouble:
                break
        if opts.image and not used:
            print(f'FAIL {name}: no round used the image')
            failed.append(name)
    finally:
        if watch:
            watch.stop()
        if opts.keep:
            print(f'kept: {work}')
        else:
            shutil.rmtree(work, ignore_errors=True)
    return failed


def counted(yo, name, trees, opts):
    """Tree 0, each other tree, and tree 0 again after each: what the registries hold at tree 0 does not grow."""
    stays = {}
    for line in (ROOT / 'src/module-variables.tsv').read_text().splitlines():
        cells = line.split('\t')
        if not line.startswith('#') and cells[2] == 'state':
            stays[cells[1]] = stays.get(cells[1], False) or len(cells) > 4
    trees = [t for _, t in trees]
    work = pathlib.Path(tempfile.mkdtemp(prefix='rebuild-counts.'))
    warm, out = work / 'warm', work / 'counts'
    warm.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith('YO_')}
    env.update(YO_BUILD_NO_CACHE='1', NO_COLOR='1', YO_NO_UPDATE_CHECK='1', YO_REGISTRY_COUNTS=str(out), YO_MAIN_STACK_MB='4096')
    put(trees[0], {}, warm)
    watch, last, wrong, n = Build([yo, 'build', '--watch', '--poll-ms', '100', '--profile', '--std-path', str(ROOT / 'std')], warm, env), None, {}, 0
    try:
        # The first two visits fill the memos.
        for k in [0, 1, 0] + [j for i in range(1, len(trees)) for j in (i, 0)]:
            if n:
                os.kill(watch.p.pid, signal.SIGSTOP)
                put(trees[k], before, warm)
                os.utime(warm / 'build.yo')
                os.kill(watch.p.pid, signal.SIGCONT)
            before, n = trees[k], n + 1
            trouble = watch.round(n, opts.limit)
            if trouble:
                print(f'FAIL {name}: {trouble}')
                return [name]
            if k:
                other = k
                continue
            out.unlink(missing_ok=True)
            os.kill(watch.p.pid, signal.SIGUSR2)
            end = time.time() + 30
            while not (out.exists() and out.read_text().endswith('\nend 0\n')):
                if time.time() > end:
                    print(f'FAIL {name}: no counts: is {yo} made with registry_counts.py?')
                    return [name]
                time.sleep(0.05)
            now = {re.sub(r'_m\d+$', '', l.rsplit(' ', 1)[0]): int(l.rsplit(' ', 1)[1]) for l in out.read_text().splitlines()}
            if last and n > 3:
                for v, size in now.items():
                    if size != last[v] and stays.get(v) is False:
                        wrong.setdefault(v, []).append(f'{last[v]} -> {size} by tree {other}')
            last = now
    finally:
        watch.stop()
        shutil.rmtree(work, ignore_errors=True)
    print(f'{"FAIL" if wrong else "ok  "} {name}: {n} rounds, {len(last)} variables')
    for v, how in wrong.items():
        print(f'  {v}: ' + ', '.join(how))
    return [name] if wrong else []


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('yo'); ap.add_argument('case', nargs='*')
    ap.add_argument('--commits'); ap.add_argument('--root', default='src/main.yo'); ap.add_argument('--part', default='1/1')
    ap.add_argument('--counts', action='store_true'); ap.add_argument('--keep', action='store_true'); ap.add_argument('--only-c', action='store_true'); ap.add_argument('--image', type=lambda p: str(pathlib.Path(p).resolve())); ap.add_argument('--limit', type=int, default=7200, help='seconds that a round may take')
    o = ap.parse_args()
    # A gate that is ended from outside stops its watch too: the watch leads a session of its own.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
    yo = str(pathlib.Path(o.yo).resolve())
    if o.commits:
        k, n = map(int, o.part.split('/'))
        failed = run(yo, o.commits, committed(o.commits, o.root, (k, n)), o)
    else:
        base = ROOT / 'tests' / 'rebuild'
        cases = [base / c for c in o.case] or sorted(p for p in base.iterdir() if p.is_dir())
        failed = [f for c in cases for f in counted(yo, c.name, written(c), o)] if o.counts else \
                 [f for c in cases for f in run(yo, c.name, written(c), o, (c / 'fails').read_text().split() if (c / 'fails').exists() else [])]
    print(f'rebuild_gate: {"FAIL: " + ", ".join(failed) if failed else "PASS"}')
    return bool(failed)


if __name__ == '__main__':
    sys.exit(main())
