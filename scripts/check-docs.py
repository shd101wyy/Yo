#!/usr/bin/env python3
"""The docs gates: doc examples, links, en/zh parity.

Five checks over the user manuals (`docs/en-US`, `docs/zh-CN`) and the READMEs
(plans/reference/AGENT_KNOWLEDGE_CONSOLIDATION.md K5). CI's `docs-checks` job
runs them as a blocking gate.

  examples  Every complete-program ```yo block is run through the compiler.
            A block is a complete program when its fence is not `yo ignore`
            and its code (comments aside) contains `export(`, `test(` or
            `main ::` (the docs audit's `export(`/`test(` classification, plus
            the blocks that define `main` but leave out its export), or when
            its fence declares `expect=E0xxx`.
            Oracle: a block with a top-level `test(` runs through `yo test`
            (`yo check` swallows test-body errors by design: a type error
            inside `test("..", { ... })` passes it, measured 2026-11-21 with
            v0.2.79; `--test-bodies` stops the swallowing but takes another
            inference path with known false positives, src/main.yo), and
            `yo test` also runs the body;
            every other block through `yo check`. A block passes when the
            oracle succeeds, or, for ```yo expect=E0917[,E0901], when it fails
            AND reports every listed code. Fragments (no `export(`/`test(`) are
            counted, not checked: `yo fmt --check ./docs` already proves they
            parse. Identical sources (the en/zh copies) are checked once.
  links     Every relative link in docs/**, README.md and CONTRIBUTING.md
            resolves; a `#anchor` names a heading of the target page (GitHub
            slug rules, `<a id/name>` anchors included); and the BUNDLE rule:
            only docs/en-US ships in a release (`yo context --doc` prints it),
            so a link from docs/en-US to anything outside docs/en-US is dead
            there and is flagged.
  parity    docs/en-US and docs/zh-CN hold the same pages, and each page pair
            has the same number of ```yo fences and of H2 headings.
            docs/zh-CN/README.md and CONTRIBUTING.md translate the root files
            and are paired with them instead.
  compile   (--compile) Every complete program that exports `main` is compiled
            and linked to an executable with --yo, and not run: `yo check` stops
            before codegen. Always the whole tree. NO_LINK lists the programs
            that cannot be linked alone, and why.
  pack      pack/context.md stays within its byte cap (24 KB,
            plans/reference/YO_CONTEXT.md D2): what overflows goes to a manual.

Usage:
  scripts/check-docs.py [--yo PATH] [--jobs N] [--changed BASE]
                        [--checks examples,links,parity,pack]
                        [--compile [--backend c|llvm]]

  --changed BASE   examples: only blocks in Markdown files changed between BASE
                   and HEAD (`git diff BASE...HEAD`). links, parity and pack
                   always run over the whole tree: they take seconds, and a renamed
                   heading breaks links in files the diff never touched.

Run from the repository root. Prints a summary (counts per check), then each
failure. Exit 1 on any finding.
"""
import argparse
import concurrent.futures
import hashlib
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
EN = ROOT / 'docs' / 'en-US'
ZH = ROOT / 'docs' / 'zh-CN'
# zh-CN pages that translate a root file rather than an en-US page.
ROOT_TRANSLATIONS = {'README.md': 'README.md', 'CONTRIBUTING.md': 'CONTRIBUTING.md'}
EXAMPLE_FILES_EXTRA = ['README.md', 'pack/context.md']
LINK_FILES_EXTRA = ['README.md', 'CONTRIBUTING.md']

FENCE_OPEN = re.compile(r'^(\s*)(`{3,}|~{3,})(.*)$')
PROGRAM = re.compile(r'export\(|test\(|\bmain ::')
TOP_TEST = re.compile(r'^\s*test\(', re.M)
EXPORT_MAIN = re.compile(r'^\s*export\([^)]*\bmain\b', re.M)
EXPECT = re.compile(r'^expect=((?:E\d{4})(?:,E\d{4})*)$')
ERROR_CODE = re.compile(r'error\[(E\d{4})\]')


def rel(p: pathlib.Path) -> str:
    try:
        return str(p.relative_to(ROOT))
    except ValueError:
        return str(p)


def md_files(*dirs):
    out = []
    for d in dirs:
        out += sorted(d.rglob('*.md'))
    return out


# ---------------------------------------------------------------- Markdown scan

def scan(path: pathlib.Path):
    """Split a Markdown file into fenced blocks and prose lines.

    Returns (blocks, prose): blocks are dicts (line, info, src); prose is a list
    of (line_no, text) for lines outside any fence. A fence closes on a line of
    the same character, at least as long, with nothing after it (CommonMark).
    """
    blocks, prose = [], []
    lines = path.read_text(encoding='utf-8', errors='replace').splitlines()
    i = 0
    while i < len(lines):
        m = FENCE_OPEN.match(lines[i])
        if not m or (m.group(2)[0] == '`' and '`' in m.group(3)):
            prose.append((i + 1, lines[i]))
            i += 1
            continue
        indent, fence, info = len(m.group(1)), m.group(2), m.group(3).strip()
        body, j = [], i + 1
        while j < len(lines):
            s = lines[j].strip()
            if s and s[0] == fence[0] and set(s) == {fence[0]} and len(s) >= len(fence):
                break
            # Strip the fence's own indentation (a block nested in a list item).
            ln = lines[j]
            k = 0
            while k < indent and k < len(ln) and ln[k] == ' ':
                k += 1
            body.append(ln[k:])
            j += 1
        blocks.append({'line': i + 1, 'info': info, 'src': '\n'.join(body) + '\n'})
        i = j + 1
    return blocks, prose


def yo_info(info: str):
    """(is_yo, ignore, expected_codes) for a fence info string."""
    words = info.split()
    if not words or words[0] != 'yo':
        return False, False, []
    ignore = 'ignore' in words[1:]
    expect = []
    for w in words[1:]:
        m = EXPECT.match(w)
        if m:
            expect += m.group(1).split(',')
    return True, ignore, expect


# ---------------------------------------------------------------- examples

def changed_files(base: str):
    for spec in (f'{base}...HEAD', base):   # three-dot; two-dot if no merge base
        r = subprocess.run(['git', 'diff', '--name-only', spec, '--'],
                           cwd=ROOT, capture_output=True, text=True)
        if r.returncode == 0:
            return {ROOT / f for f in r.stdout.split()}
    sys.exit(f'check-docs: cannot diff against {base!r}: {r.stderr.strip()}')


def strip_comments(src: str) -> str:
    """The block without `//` comments and blank lines: the en/zh copies of a
    block differ only in their comments, so they share one compiler run."""
    out = []
    for line in src.splitlines():
        in_str, i, cut = False, 0, len(line)
        while i < len(line):
            c = line[i]
            if in_str and c == '\\':
                i += 2
                continue
            if c == '"':
                in_str = not in_str
            elif not in_str and line.startswith('//', i):
                cut = i
                break
            i += 1
        s = line[:cut].rstrip()
        if s:
            out.append(s)
    return '\n'.join(out)


def block_key(src: str, is_test: bool) -> str:
    return hashlib.sha256(((is_test and 'T' or 'C') + strip_comments(src)).encode()).hexdigest()


def run_compile(yo: str, std: str, src: str, backend, timeout: int):
    """Compile one program to an executable in a fresh directory: (rc, output, secs).

    `--no-cache`: the C (or IR) is compiled and linked here, never taken from the
    cache that checkouts share. Nothing is run."""
    with tempfile.TemporaryDirectory(prefix='yo-doc-compile-') as td:
        (pathlib.Path(td) / 'block.yo').write_text(src)
        cmd = [yo, 'compile', 'block.yo', '-o', 'block', '--no-cache', '--std-path', std]
        if backend:
            cmd += ['--backend', backend]
        t0 = time.time()
        try:
            r = subprocess.run(cmd, cwd=td, capture_output=True, text=True,
                               errors='replace', timeout=timeout)
        except subprocess.TimeoutExpired:
            return 124, f'timed out after {timeout}s', time.time() - t0
        rc, out = r.returncode, (r.stdout or '') + (r.stderr or '')
        if rc == 0 and not (pathlib.Path(td) / 'block').is_file():
            rc, out = 1, out + '\nerror: yo compile succeeded but wrote no executable'
        return rc, out, time.time() - t0


def run_block(yo: str, std: str, src: str, is_test: bool, timeout: int):
    """Run one block through its oracle in a fresh directory: (rc, output, secs)."""
    with tempfile.TemporaryDirectory(prefix='yo-doc-block-') as td:
        name = 'block.test.yo' if is_test else 'block.yo'
        (pathlib.Path(td) / name).write_text(src)
        cmd = ([yo, 'test', name, '--disable-sanitize', '--std-path', std] if is_test
               else [yo, 'check', name, '--std-path', std])
        t0 = time.time()
        try:
            r = subprocess.run(cmd, cwd=td, capture_output=True, text=True,
                               timeout=timeout)
            return r.returncode, (r.stdout or '') + (r.stderr or ''), time.time() - t0
        except subprocess.TimeoutExpired:
            return 124, f'timed out after {timeout}s', time.time() - t0


def first_error(out: str) -> str:
    for ln in out.splitlines():
        if ln.startswith('error[') or ln.startswith('error:'):
            return ln.strip()[:160]
    for ln in out.splitlines():
        if 'error' in ln.lower() or 'FAIL' in ln:
            return ln.strip()[:160]
    tail = [ln for ln in out.splitlines() if ln.strip()]
    return tail[-1].strip()[:160] if tail else '(no output)'


def example_files():
    return md_files(EN, ZH) + [ROOT / f for f in EXAMPLE_FILES_EXTRA if (ROOT / f).exists()]


def check_examples(args, report):
    files = example_files()
    if args.changed:
        changed = changed_files(args.changed)
        files = [f for f in files if f in changed]
    total = ignored = fragments = 0
    programs = []                     # (file, line, src, is_test, expect)
    for f in files:
        for b in scan(f)[0]:
            is_yo, ignore, expect = yo_info(b['info'])
            if not is_yo:
                continue
            total += 1
            if ignore:
                ignored += 1
            elif expect or PROGRAM.search(strip_comments(b['src'])):
                programs.append((f, b['line'], b['src'], bool(TOP_TEST.search(b['src'])), expect))
            else:
                fragments += 1

    unique = {}
    for p in programs:
        key = block_key(p[2], p[3])
        unique.setdefault(key, (p[2], p[3]))
    std = str(ROOT / 'std')
    results = {}
    t0 = time.time()
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = {ex.submit(run_block, args.yo, std, src, is_test, args.timeout): key
                for key, (src, is_test) in unique.items()}
        for fu in concurrent.futures.as_completed(futs):
            results[futs[fu]] = fu.result()
            if args.progress:
                print(f'  examples: {len(results)}/{len(unique)}', file=sys.stderr)
    wall = time.time() - t0

    fails = []
    for f, line, src, is_test, expect in programs:
        key = block_key(src, is_test)
        rc, out, _ = results[key]
        codes = sorted(set(ERROR_CODE.findall(out)))
        oracle = 'yo test' if is_test else 'yo check'
        if expect:
            missing = [c for c in expect if c not in codes]
            if rc == 0:
                fails.append((f, line, oracle, f'expected {",".join(expect)} but it passed'))
            elif missing:
                fails.append((f, line, oracle, f'expected {",".join(expect)}, got '
                              f'{",".join(codes) or "no code"}: {first_error(out)}'))
        elif rc != 0:
            fails.append((f, line, oracle, f'{",".join(codes) or "rc=" + str(rc)}: {first_error(out)}'))

    scope = f'files changed vs {args.changed}' if args.changed else 'all files'
    report['summary'].append(
        f'examples: {len(programs)} program blocks ({len(unique)} unique) checked, '
        f'{len(fails)} failed; {fragments} fragments not checked, {ignored} `yo ignore`; '
        f'{total} ```yo blocks in {len(files)} files ({scope}); {wall:.0f}s with {args.jobs} jobs')
    report['failures'] += [f'EXAMPLE {rel(f)}:{line} [{oracle}] {msg}' for f, line, oracle, msg in fails]


# ---------------------------------------------------------------- compile

# The programs that cannot be compiled and linked alone, each named by a line of
# its code (so one entry covers the en and zh copies): that line, the failure
# that is expected of it, and why. An entry whose program compiles, fails in
# another way or is gone fails the check.
NO_LINK = {
    'extern("Yo", add : (fn(a : i32, b : i32) -> i32));': (
        re.compile(r"undefined symbol: add\b|undefined reference to .add'"),
        'BUILD_SYSTEM.md, "Cross-Module Linking": `add` is in the static library '
        'that the page\'s build.yo builds from add.yo and links in'),
    '"\\"vec.h\\"",': (
        re.compile(r"vec\.h.* (file not found|No such file)"),
        'FFI.md, "A first binding": the page shows vec.h and vec.c of its own library'),
}

COMPILE_ERROR = re.compile(r'\berror(\[E\d{4}\])?:|undefined reference|undefined symbol')


def compile_errors(out: str) -> str:
    """The first lines that name the failure: Yo's, the C compiler's or the linker's."""
    hits = [ln.strip()[:200] for ln in out.splitlines() if COMPILE_ERROR.search(ln)]
    return '\n          '.join(hits[:3]) if hits else first_error(out)


def check_compile(args, report):
    """Every complete program (a block that exports `main`) compiles and links.

    `yo check` stops before codegen, so a program can pass it and have C that does
    not compile. Always the whole tree, whatever --changed says: a change to the
    compiler breaks programs of pages that no diff touches."""
    programs = []                     # (file, line, src, its NO_LINK key or None)
    for f in example_files():
        for b in scan(f)[0]:
            is_yo, ignore, expect = yo_info(b['info'])
            if is_yo and not ignore and not expect and EXPORT_MAIN.search(strip_comments(b['src'])):
                lines = {ln.strip() for ln in strip_comments(b['src']).splitlines()}
                programs.append((f, b['line'], b['src'], next((k for k in NO_LINK if k in lines), None)))

    unique = {}
    for _, _, src, _ in programs:
        unique.setdefault(block_key(src, False), src)
    std = str(ROOT / 'std')
    t0 = time.time()
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as ex:
        futs = {key: ex.submit(run_compile, args.yo, std, src, args.backend, args.timeout)
                for key, src in unique.items()}
        results = {key: fu.result() for key, fu in futs.items()}
    wall = time.time() - t0

    fails, excepted = [], 0
    for f, line, src, key in programs:
        rc, out, _ = results[block_key(src, False)]
        where = f'COMPILE {rel(f)}:{line}'
        if key is None:
            if rc != 0:
                fails.append(f'{where} rc={rc}\n          {compile_errors(out)}')
            continue
        excepted += 1
        expected, why = NO_LINK[key]
        if rc == 0:
            fails.append(f'{where} compiles and links, so its NO_LINK entry in scripts/check-docs.py '
                         f'is not needed any more: remove it ({why})')
        elif not expected.search(out):
            fails.append(f'{where} rc={rc}, not the failure its NO_LINK entry expects ({why})'
                         f'\n          {compile_errors(out)}')
    for key in NO_LINK.keys() - {p[3] for p in programs}:
        fails.append(f'COMPILE no program has the line `{key}`: remove its NO_LINK entry '
                     f'in scripts/check-docs.py')
    report['summary'].append(
        f'compile: {len(programs)} programs ({len(unique)} unique) compiled to executables '
        f'with the {args.backend or "default"} backend, {len(fails)} failed, {excepted} expected '
        f'not to link (NO_LINK); {wall:.0f}s with {args.jobs} jobs')
    report['failures'] += fails


# ---------------------------------------------------------------- links

INLINE_CODE = re.compile(r'(`+)(?:(?!\1).)+?\1')
INLINE_LINK = re.compile(r'!?\[(?:[^\[\]]|\[[^\]]*\])*\]\(\s*(<[^>]*>|[^\s)]+(?:\([^)]*\)[^\s)]*)*)(?:\s+"[^"]*"|\s+\'[^\']*\')?\s*\)')
REF_DEF = re.compile(r'^\s{0,3}\[[^\]]+\]:\s*(<[^>]*>|\S+)')
HTML_LINK = re.compile(r'<(?:a|img|source)\b[^>]*?\b(?:href|src|srcset)\s*=\s*"([^"]+)"', re.I)
HTML_ANCHOR = re.compile(r'<a\b[^>]*?\b(?:id|name)\s*=\s*"([^"]+)"', re.I)
HEADING = re.compile(r'^ {0,3}(#{1,6})\s+(.*?)\s*#*\s*$')


def github_slug(text: str) -> str:
    """GitHub's heading id: the rendered text, lowercased, punctuation removed,
    spaces to hyphens (github-slugger). Python's Unicode `\\w` keeps CJK."""
    t = re.sub(r'!?\[([^\]]*)\]\([^)]*\)', r'\1', text)    # links -> their text
    t = re.sub(r'<[^>]+>', '', t)                          # inline HTML
    t = t.replace('`', '')
    t = t.strip().lower()
    t = re.sub(r'[^\w\- ]', '', t)
    return t.replace(' ', '-')


_anchor_cache = {}


def anchors_of(path: pathlib.Path):
    if path not in _anchor_cache:
        seen, ids = {}, set()
        _, prose = scan(path)
        for _, line in prose:
            m = HEADING.match(line)
            if m:
                s = github_slug(m.group(2))
                n = seen.get(s, 0)
                ids.add(s if n == 0 else f'{s}-{n}')
                seen[s] = n + 1
            for a in HTML_ANCHOR.findall(line):
                ids.add(a.lower())
        _anchor_cache[path] = ids
    return _anchor_cache[path]


def links_in(path: pathlib.Path):
    for n, line in scan(path)[1]:
        text = INLINE_CODE.sub('', line)
        for m in INLINE_LINK.finditer(text):
            yield n, m.group(1)
        m = REF_DEF.match(text)
        if m:
            yield n, m.group(1)
        for h in HTML_LINK.findall(text):
            yield n, h.split()[0]


def check_links(args, report):
    files = md_files(ROOT / 'docs') + [ROOT / f for f in LINK_FILES_EXTRA if (ROOT / f).exists()]
    checked = broken = bundle = anchors = 0
    fails = []
    for f in files:
        in_en = EN in f.parents
        for n, raw in links_in(f):
            target = raw[1:-1] if raw.startswith('<') else raw
            if re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:', target) or target.startswith('//'):
                continue                                    # external: http:, mailto:, ...
            checked += 1
            path_part, _, anchor = target.partition('#')
            path_part = urllib.parse.unquote(path_part)
            if not path_part:
                dest = f
            elif path_part.startswith('/'):
                dest = (ROOT / path_part.lstrip('/')).resolve()
            else:
                dest = (f.parent / path_part).resolve()
            if not dest.exists():
                broken += 1
                fails.append(f'LINK    {rel(f)}:{n} {raw} -> {rel(dest)} does not exist')
                continue
            if in_en and path_part and EN != dest and EN not in dest.parents:
                bundle += 1
                fails.append(f'BUNDLE  {rel(f)}:{n} {raw} -> {rel(dest)} is outside docs/en-US '
                             f'(dead in a release bundle / `yo context --doc`)')
            if anchor and dest.is_file() and dest.suffix == '.md':
                a = urllib.parse.unquote(anchor).lower()
                if a not in anchors_of(dest):
                    anchors += 1
                    fails.append(f'ANCHOR  {rel(f)}:{n} {raw} -> no heading #{anchor} in {rel(dest)}')
    report['summary'].append(
        f'links: {checked} relative links in {len(files)} files; {broken} broken, '
        f'{bundle} outside docs/en-US from docs/en-US, {anchors} unresolved anchors')
    report['failures'] += fails


# ---------------------------------------------------------------- parity

def page_counts(path: pathlib.Path):
    blocks, prose = scan(path)
    yo = sum(1 for b in blocks if yo_info(b['info'])[0])
    h2 = sum(1 for _, line in prose if re.match(r'^ {0,3}##\s', line))
    return yo, h2


def check_parity(args, report):
    en = {str(p.relative_to(EN)) for p in EN.rglob('*.md')}
    zh = {str(p.relative_to(ZH)) for p in ZH.rglob('*.md')}
    fails = []
    for p in sorted(en - zh):
        fails.append(f'PARITY  docs/en-US/{p} has no docs/zh-CN/{p}')
    pairs = [(EN / p, ZH / p) for p in sorted(en & zh)]
    for p in sorted(zh - en):
        if p in ROOT_TRANSLATIONS and (ROOT / ROOT_TRANSLATIONS[p]).exists():
            pairs.append((ROOT / ROOT_TRANSLATIONS[p], ZH / p))
        else:
            fails.append(f'PARITY  docs/zh-CN/{p} has no docs/en-US/{p}')
    for a, b in pairs:
        (ya, ha), (yb, hb) = page_counts(a), page_counts(b)
        if ya != yb:
            fails.append(f'PARITY  {rel(a)} vs {rel(b)}: ```yo blocks {ya} vs {yb}')
        if ha != hb:
            fails.append(f'PARITY  {rel(a)} vs {rel(b)}: H2 headings {ha} vs {hb}')
    report['summary'].append(
        f'parity: {len(en)} en-US pages, {len(zh)} zh-CN pages, {len(pairs)} pairs compared; '
        f'{len(fails)} differences')
    report['failures'] += fails


# ---------------------------------------------------------------- pack

PACK = ROOT / 'pack' / 'context.md'
PACK_CAP = 24576


def check_pack(args, report):
    size = PACK.stat().st_size
    report['summary'].append(f'pack: {rel(PACK)} is {size} bytes (cap {PACK_CAP})')
    if size > PACK_CAP:
        report['failures'].append(
            f'PACK    {rel(PACK)} is {size} bytes, over the {PACK_CAP}-byte cap: '
            f'move depth into a manual')


# ---------------------------------------------------------------- main

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--yo', default='yo', help='yo binary (default: yo on PATH)')
    ap.add_argument('--jobs', type=int, default=max(1, min(6, (os.cpu_count() or 2) - 1)))
    ap.add_argument('--timeout', type=int, default=600, help='seconds per example')
    ap.add_argument('--changed', metavar='BASE', help='examples: only files changed vs BASE')
    ap.add_argument('--checks', default='examples,links,parity,pack')
    ap.add_argument('--compile', action='store_true',
                    help='also compile every program to an executable (needs a C compiler '
                         "and the tree's own compiler as --yo)")
    ap.add_argument('--backend', choices=('c', 'llvm'), help='--compile: the backend (default: yo\'s)')
    ap.add_argument('--progress', action='store_true', help='example progress on stderr')
    args = ap.parse_args()

    checks = [c.strip() for c in args.checks.split(',') if c.strip()]
    unknown = set(checks) - {'examples', 'links', 'parity', 'pack'}
    if unknown:
        ap.error(f'unknown check(s): {", ".join(sorted(unknown))}')
    if args.compile:
        checks.append('compile')
    report = {'summary': [], 'failures': []}
    if 'examples' in checks or args.compile:
        r = subprocess.run([args.yo, '--version'], capture_output=True, text=True)
        report['summary'].append(f'checker: {args.yo} ({(r.stdout or r.stderr).strip()}), std: std/')
    for name, fn in (('links', check_links), ('parity', check_parity), ('pack', check_pack),
                     ('examples', check_examples), ('compile', check_compile)):
        if name in checks:
            fn(args, report)

    print('docs checks')
    for s in report['summary']:
        print(f'  {s}')
    if report['failures']:
        print(f'\n{len(report["failures"])} finding(s):')
        for f in report['failures']:
            print(f'  {f}')
    else:
        print('\nno findings')
    return 0 if not report['failures'] else 1


if __name__ == '__main__':
    sys.exit(main())
