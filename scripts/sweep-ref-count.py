#!/usr/bin/env python3
"""sweep-ref-count.py — regenerate the `ref_count` -> `strong_count` sweep (VERDICTS-70 Q4, row 6).

    scripts/sweep-ref-count.py [--yo PATH] [--std-path DIR] [--dry-run] [--report FILE] [PATH...]

`Rc.strong_count(&h)` / `Arc.strong_count(&h)` (and the `weak_count` twins) replaced the
polymorphic `ref_count(h)` builtin. The builtin answered 1 for any value type and needed no
type spelled at the call, so the rewrite is type-directed: at an `Rc`-typed place the call
becomes `Rc.strong_count(&x)`, at an `Arc`-typed one `Arc.strong_count(&x)`.

The receiver's type comes from the compiler: `<yo> lsp` hover on the receiver's last member
token (or on its head for an index, a call or a deref). Run it with a `yo` that still has the
builtin — a released one, the seed on PATH — because it evaluates every site to type its
receiver. A compiler built from the swept tree no longer knows `ref_count`, so there a site
after the first error of its block has no hover and is reported left.

    python3 scripts/sweep-ref-count.py            # --yo <path> to name the compiler

What it rewrites, under the given PATHs (default `tests src std`):

  - a CODE site `ref_count(x)` whose receiver is `Rc(..)` or `Arc(..)`: the method call. A
    receiver that opens with a parenthesized primary and goes on after it takes the borrow
    around the whole of it (`&((p).* .k)`, not `&(p).* .k`); a name bound as a reference
    (`r : &Rc(T)`, `r := &h`) is reached through it (`&r.*`);
  - a site inside a template's `${..}` body (hover does not reach one) whose receiver text
    is a hovered code site's: on the same line, or anywhere in the file when every hovered
    site of that receiver agrees;
  - the mirror of such a code site in a string literal on the same line (an assert's
    message, `"ref_count(b1) == 2"`).

Everything else it leaves and REPORTS, because each needs a person: a value type (a value has
no count: the assertion goes), a raw cell primitive or a newtype over one (the test reads the
count through its own helper or method), a `Weak`, a `Box`, a receiver the hover did not
type, and a receiver that is a `match` arm's or a destructuring's binding (borrowed or owned
as its scrutinee is, which the hover does not say). These fail the run (exit 1). A comment,
prose in a literal (a test's name, an error message) and the name in code where it starts no
call (a payload's field: the name is free now) are listed as notes and never fail it: the
cell header's C field is still `ref_count`, and a record may cite the old builtin.
Idempotent: a swept tree has no site left, and it exits 0.

It rewrites no comment, never opens a file under plans/, issues/ or code-reviews/ (the
records keep the old name), and never commits. No third-party dependencies.
"""
import argparse
import bisect
import json
import os
import re
import shutil
import subprocess
import sys
import time

def _repo_root():
    """The tree the script belongs to: its git toplevel, else the directory above it."""
    here = os.path.dirname(os.path.abspath(__file__))
    try:
        out = subprocess.run(['git', '-C', here, 'rev-parse', '--show-toplevel'],
                             stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=30)
        root = out.stdout.decode().strip()
        if out.returncode == 0 and os.path.isdir(os.path.join(root, 'std')):
            return root
    except Exception:
        pass
    return os.path.abspath(os.path.join(here, '..'))


ROOT = os.environ.get('SWEEP_ROOT') or _repo_root()
NAME = 'ref_count'
DEFAULT_PATHS = ['tests', 'src', 'std']
SKIP_DIRS = {'.git', 'yo-out', 'node_modules', 'vendor', 'plans', 'issues', 'code-reviews'}
IDENT = re.compile(r'[A-Za-z_][A-Za-z0-9_]*')
NUM = re.compile(r'\d+')
OPEN = {'(': ')', '[': ']', '{': '}'}


# ---------------------------------------------------------------- lexer
def source_kinds(text):
    """One kind per character: 'code', 'com' (a comment), 'str' (a string literal's or a
    char literal's text), 'tpl' (a template's text).

    A template's `${ ... }` body is code. The rules are src/lexer.yo's: `//` and `/* */`
    comments, `"..."` strings and `'c'` char literals with `\\` escapes, backtick templates
    whose `\\` escapes and `${` bodies are lexed as there.
    """
    n = len(text)
    kinds = ['code'] * n

    def mark(s, e, kind):
        for k in range(s, min(e, n)):
            kinds[k] = kind

    def skip_literal(j, quote):
        while j < n and text[j] != quote and text[j] != '\n':
            j += 2 if text[j] == '\\' else 1
        return min(j + 1, n)

    def template_text(j):
        """Template text from j on. Returns (end, opened_body): `opened_body` is true
        when a `${` opened a code body, which the main loop then lexes."""
        while j < n:
            if text[j] == '\\':
                mark(j, j + 2, 'tpl'); j += 2; continue
            if text[j] == '`':
                mark(j, j + 1, 'tpl'); return j + 1, False
            if text.startswith('${', j):
                mark(j, j + 2, 'tpl')
                return j + 2, True
            mark(j, j + 1, 'tpl'); j += 1
        return n, False

    i = 0
    depths = []            # one brace depth per `${` body we are inside
    while i < n:
        c = text[i]
        if text.startswith('//', i):
            j = text.find('\n', i)
            j = n if j < 0 else j
            mark(i, j, 'com'); i = j; continue
        if text.startswith('/*', i):
            j = text.find('*/', i + 2)
            j = n if j < 0 else j + 2
            mark(i, j, 'com'); i = j; continue
        if c == '"' or c == "'":
            j = skip_literal(i + 1, c)
            mark(i, j, 'str'); i = j; continue
        if c == '`':
            mark(i, i + 1, 'tpl')
            i, body = template_text(i + 1)
            if body:
                depths.append(1)
            continue
        if c in '([{':
            if depths:
                depths[-1] += 1
            i += 1; continue
        if c in ')]}':
            if depths:
                depths[-1] -= 1
                if depths[-1] == 0 and c == '}':
                    depths.pop()          # the body is over: back to the template's text
                    mark(i, i + 1, 'tpl')
                    i, body = template_text(i + 1)
                    if body:
                        depths.append(1)
                    continue
            i += 1; continue
        i += 1
    return kinds


def match_close(text, i, mask):
    """Index of the bracket closing text[i] (one of `([{`), or -1."""
    want = OPEN[text[i]]
    depth = 0
    n = len(text)
    while i < n:
        if mask is None or mask[i]:
            c = text[i]
            if c in '([{':
                depth += 1
            elif c in ')]}':
                depth -= 1
                if depth == 0:
                    return i if c == want else -1
        i += 1
    return -1


def top_level_split(t, sep):
    """Split `t` at the occurrences of `sep` that are outside every bracket."""
    depth = 0
    parts = []
    cur = ''
    i = 0
    n = len(t)
    while i < n:
        c = t[i]
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
        if depth == 0 and t.startswith(sep, i):
            parts.append(cur); cur = ''; i += len(sep); continue
        cur += c; i += 1
    parts.append(cur)
    return parts


def site_spans(text):
    """Every `ref_count(` in `text`, with the source kind at its name.

    `kind`: 'code' (also inside a template's `${..}`); 'comment'; 'text' (a string literal's
    or a template's text, with a closed receiver); 'prose' (in a literal, no closing paren:
    `ref_count()` in a sentence). `code` is true for a code site.
    """
    out = []
    kinds = source_kinds(text)
    n = len(text)
    for m in re.finditer(r'(?<![\w.])' + NAME + r'\s*\(', text):
        where = kinds[m.start()]
        i = m.end()
        depth = 1
        limit = n
        if where != 'code':
            nl = text.find('\n', m.start())
            limit = n if nl < 0 else nl
        closed = False
        while i < limit:
            c = text[i]
            if c in '([{':
                depth += 1
            elif c in ')]}':
                depth -= 1
                if c == ')' and depth == 0:
                    closed = True
                    break
            elif c in '`"':
                break
            i += 1
        if where == 'code':
            kind = 'code'
        elif where == 'com':
            kind = 'comment'
        else:
            kind = 'text' if closed else 'prose'
        out.append({'start': m.start(), 'lp': m.end() - 1, 'rp': i if closed else -1,
                    'recv': text[m.end():i] if closed else '', 'kind': kind,
                    'code': where == 'code', 'closed': closed})
    return out, [k == 'code' for k in kinds]


def other_code_mentions(text, code, sites):
    """`ref_count` in code that starts no call (a field, a binding): its offsets."""
    taken = set(s['start'] for s in sites)
    out = []
    for m in re.finditer(r'(?<![\w.])' + NAME + r'(?![\w])', text):
        if code[m.start()] and m.start() not in taken:
            out.append(m.start())
    return out


# ---------------------------------------------------------------- LSP
class LSP:
    """A `yo lsp` session over stdio (the framing of scripts/lsp-strict-handshake.py)."""

    def __init__(self, yo, cwd, env):
        self.p = subprocess.Popen([yo, 'lsp'], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.DEVNULL, cwd=cwd, env=env)
        self.next_id = 1
        self.request('initialize', {
            'processId': os.getpid(), 'rootUri': 'file://' + cwd,
            'capabilities': {
                # the server's native column unit (src/lsp/server.yo): nothing is converted
                'general': {'positionEncodings': ['utf-32']},
                'textDocument': {'hover': {'contentFormat': ['plaintext']}}}}, timeout=3600)

    def _send(self, obj):
        b = json.dumps(obj).encode()
        self.p.stdin.write(b'Content-Length: %d\r\n\r\n' % len(b) + b)
        self.p.stdin.flush()

    def _read(self):
        headers = {}
        while True:
            line = self.p.stdout.readline()
            if not line:
                raise EOFError('%s: lsp closed' % sys.argv[0])
            line = line.decode().strip()
            if line == '':
                break
            k, v = line.split(':', 1)
            headers[k.lower()] = v.strip()
        return json.loads(self.p.stdout.read(int(headers['content-length'])))

    def notify(self, method, params):
        self._send({'jsonrpc': '2.0', 'method': method, 'params': params})

    def request(self, method, params, timeout=3600):
        rid = self.next_id
        self.next_id += 1
        self._send({'jsonrpc': '2.0', 'id': rid, 'method': method, 'params': params})
        t0 = time.time()
        while True:
            if time.time() - t0 > timeout:
                raise TimeoutError('lsp: %s: no answer in %ds' % (method, timeout))
            msg = self._read()
            if msg.get('id') == rid:      # anything else is a notification: dropped
                if 'error' in msg:
                    raise RuntimeError('lsp: %s: %s' % (method, json.dumps(msg['error'])[:300]))
                return msg.get('result')

    def open(self, path, text):
        self.notify('textDocument/didOpen', {'textDocument': {
            'uri': 'file://' + path, 'languageId': 'yo', 'version': 1, 'text': text}})

    def hover(self, path, line, character):
        r = self.request('textDocument/hover', {'textDocument': {'uri': 'file://' + path},
                                                'position': {'line': line, 'character': character}})
        if not r:
            return None
        c = r.get('contents')
        if isinstance(c, dict):
            return c.get('value')
        if isinstance(c, list):
            return '\n'.join(x.get('value', '') for x in c if isinstance(x, dict))
        return str(c)

    def definition(self, path, line, character):
        r = self.request('textDocument/definition', {'textDocument': {'uri': 'file://' + path},
                                                     'position': {'line': line, 'character': character}})
        if not r:
            return None
        if isinstance(r, dict):
            r = [r]
        for loc in r:
            if loc.get('uri') == 'file://' + path:
                return loc['range']['start']
        return None

    def close(self):
        try:
            self.p.stdin.close()
            self.p.wait(timeout=30)
        except Exception:
            self.p.kill()


def hover_type(h):
    """The `: type` line of a hover block, or None."""
    if not h:
        return None
    for line in h.split('\n'):
        s = line.strip()
        if s.startswith(': '):
            return s[2:].strip()
    return None


# ---------------------------------------------------------------- the receiver's type
class Unknown(Exception):
    """The receiver's type is not one the sweep decides alone; `str(e)` says why."""


def split_postfix(expr):
    """(primary, ops) of a receiver. primary is ('id', name, offset) or ('paren', text)
    and ops are, in order, ('member', name, offset) | ('field', N, offset) | ('deref',)
    | ('call', args); the offsets are into `expr`."""
    lead = len(expr) - len(expr.lstrip())
    e = expr.strip()
    n = len(e)
    m = IDENT.match(e, 0)
    if m:
        primary = ('id', m.group(0), lead + m.start())
        i = m.end()
    elif e.startswith('('):
        j = match_close(e, 0, None)
        if j < 0:
            raise Unknown('unbalanced %s' % e[:40])
        primary = ('paren', e[:j + 1])
        i = j + 1
    else:
        raise Unknown('the receiver is not a place: %s' % e[:40])
    ops = []
    while i < n:
        c = e[i]
        if c in ' \t\n':
            i += 1; continue
        if c == '.':
            if e.startswith('.*', i):
                ops.append(('deref',)); i += 2; continue
            mm = IDENT.match(e, i + 1) or NUM.match(e, i + 1)
            if not mm:
                raise Unknown('`.` is not followed by a name: %s' % e[i:i + 24])
            if mm.re is IDENT:
                ops.append(('member', mm.group(0), lead + mm.start()))
            else:
                ops.append(('field', mm.group(0), lead + mm.start()))
            i = mm.end(); continue
        if c == '(':
            j = match_close(e, i, None)
            if j < 0:
                raise Unknown('unbalanced %s' % e[:40])
            ops.append(('call', e[i + 1:j]))
            i = j + 1; continue
        raise Unknown('not a place: %s' % e[:40])
    return primary, ops


def type_args(t):
    """(head, args) of a `Head(..)` type text, or None."""
    t = t.strip()
    if not (t.endswith(')') and '(' in t):
        return None
    head = t[:t.index('(')]
    if not re.fullmatch(r'[A-Za-z_][A-Za-z0-9_.]*', head):
        return None
    return head, [p.strip() for p in top_level_split(t[t.index('(') + 1:-1], ',')]


def fn_return(t):
    """The return type of a function type — `(x : T) -> U` or `fn(x : T) -> U` — or None."""
    t = t.strip()
    params = t[1:-1] if t.startswith('(') and t.endswith(')') else t
    parts = top_level_split(params, '->')
    if len(parts) != 2:
        return None
    head = parts[0].strip()
    if head.startswith('fn'):
        head = head[2:].strip()
    if not (head.startswith('(') and head.endswith(')')):
        return None
    return parts[1].strip()


def tuple_element(t, n):
    """Element `n` of a tuple type text, `Tuple(0 : A, 1 : B)` (labels optional), or None."""
    a = type_args(t)
    if not a:
        return None
    head, args = a
    if head not in ('Tuple', ''):
        return None
    if n >= len(args):
        return None
    return re.sub(r'^\s*[^\s:(),]+\s*:\s*', '', args[n]).strip()


def kind_of(t):
    """'Rc', 'Arc' or None: only an `Rc(..)` / `Arc(..)` receiver is mechanical. The
    kind is the type the method is called through."""
    if t.startswith('Rc(') and t.endswith(')'):
        return 'Rc'
    if t.startswith('Arc(') and t.endswith(')'):
        return 'Arc'
    return None


def describe(t):
    """What a non-mechanical receiver is, for the report."""
    if t.startswith('__yo_cell(') or t.startswith('__yo_atomic_cell('):
        return 'a raw cell primitive: the test reads it through its own helper'
    if t.startswith(('Weak(', 'ArcWeak(')):
        return 'a weak handle (its strong count is `w.strong_count()`)'
    if t.startswith('Box('):
        return 'a `Box`: uncounted, a value has no count'
    if re.fullmatch(r'[A-Z][A-Za-z0-9_]*(\(.*\))?', t):
        return 'a type of its own: a value (no count), or a newtype over a cell (its own `strong_count`)'
    return 'a value type: a value has no count'


class Classifier:
    """The type of each site's receiver, from the LSP."""

    def __init__(self, lsp, path, text):
        self.lsp = lsp
        self.path = path
        self.text = text
        self.line_starts = [0]
        for m in re.finditer('\n', text):
            self.line_starts.append(m.end())

    def line_of(self, off):
        return bisect.bisect_right(self.line_starts, off) - 1

    def pos(self, off):
        """(line, column): the column counts runes, the unit negotiated (utf-32)."""
        li = self.line_of(off)
        return li, len(self.text[self.line_starts[li]:off])

    def offset(self, line, character):
        start = self.line_starts[line]
        return start + len(self.text[start:].encode()[:len(
            self.text[start:start + character].encode())].decode())

    def hover_at(self, off):
        li, col = self.pos(off)
        return hover_type(self.lsp.hover(self.path, li, col))

    def hover(self, off):
        """The hover type at `off`. A use in a `main` body can have no hover of its
        own: then the binding's declaration is hovered."""
        t = self.hover_at(off)
        if t is not None:
            return t
        li, col = self.pos(off)
        d = self.lsp.definition(self.path, li, col)
        if d is None:
            return None
        return self.hover_at(self.offset(d['line'], d['character']))

    def declared_as_reference(self, off):
        """Whether the binding at `off` is a reference (`x : &T`, `x := &t`): the hover
        shows a reference binding's POINTEE, so a `.*` needs this. None when unclear."""
        return {'ref': True, 'owned': False}.get(self.binding_kind(off))

    def binding_kind(self, off):
        """How the binding at `off` is declared: 'ref' (`x : &T`, `x := &t`), 'owned' (`x : T`,
        `x := t`, `mut(x) := t`), 'pattern' (a `match` arm's or a destructuring's binding,
        which is borrowed or owned as its scrutinee is), or None without a declaration."""
        li, col = self.pos(off)
        d = self.lsp.definition(self.path, li, col)
        if not d:
            return None
        i = self.offset(d['line'], d['character'])
        m = IDENT.match(self.text, i)
        if not m:
            return None
        j = self._skip_ws(m.end())
        if self.text.startswith(':=', j):         # `r := &x`: a reference binding
            k = i
            while k > 0 and self.text[k - 1] in ' \t\n':
                k -= 1
            # `(x := p)` names a sub-pattern, unless it is `mut(x) := e`
            if k and self.text[k - 1] == '(' and not self.text[:k - 1].endswith('mut'):
                return 'pattern'
            return 'ref' if self._starts_with_borrow(j + 2) else 'owned'
        if self.text.startswith(':', j):          # `r : &T`
            return 'ref' if self._starts_with_borrow(j + 1) else 'owned'
        if self.text[j:j + 1] == ')':              # `mut(x) := e`, `(x : T) = e`
            j = self._skip_ws(j + 1)
            if self.text.startswith(':=', j):
                return 'ref' if self._starts_with_borrow(j + 2) else 'owned'
            if self.text.startswith('=', j):
                k = m.end()
                while k < len(self.text) and self.text[k] not in ':)':
                    k += 1
                return 'ref' if self._starts_with_borrow(k + 1) else 'owned'
        return 'pattern'

    def _skip_ws(self, k):
        while k < len(self.text) and self.text[k] in ' \t\n':
            k += 1
        return k

    def _starts_with_borrow(self, k):
        return self.text.startswith('&', self._skip_ws(k))

    def classify(self, site):
        """(kind, type): kind 'Rc' | 'Arc' | None — only a counted handle is mechanical.
        A bare name sets site['through_borrow'] when it is bound as a reference: the
        borrow of the call then reaches the handle through it (`&r.*`)."""
        primary, ops = split_postfix(site['recv'])
        base = site['lp'] + 1
        site['through_borrow'] = False
        # `Rc.clone(x)` / `Arc.clone(x)` is a handle of the same kind
        if (primary[0] == 'id' and primary[1] in ('Rc', 'Arc') and len(ops) == 2
                and ops[0][:2] == ('member', 'clone') and ops[1][0] == 'call'):
            return primary[1], '%s(..)' % primary[1]
        # A member's hover is its own type, however its base is spelled, so the walk
        # starts at the last member: `(p.add(0)).*.k` needs no type for `(p.add(0)).*`.
        start = max([i for i, op in enumerate(ops) if op[0] == 'member'], default=0)
        t = None
        for op in ops[start:]:
            if op[0] == 'member':
                mt = self.hover(base + op[2])
                if mt is None:
                    raise Unknown('no hover for `.%s`' % op[1])
                t = mt
                continue
            if t is None:
                if primary[0] != 'id':
                    raise Unknown('`%s` of a parenthesized expression' % (
                        '.*' if op[0] == 'deref' else op[0]))
                t = self.hover(base + primary[2])
                if t is None:
                    raise Unknown('no hover for `%s`' % primary[1])
            if op[0] == 'field':
                # a tuple field is read off the base's type: the hover of a numeric token
                # matches any same-named field of the row
                e = tuple_element(t, int(op[1]))
                if e is None:
                    raise Unknown('`.%s` on %s' % (op[1], t))
                t = e
            elif op[0] == 'deref':
                if t.startswith(('&', '*')):
                    t = re.sub(r'^[&*]+\s*(mut\s+)?', '', t)
                    continue
                # the hover shows a reference binding's POINTEE (`x : &Rc(T)` reads
                # `Rc(T)`), so ask the binding's own declaration
                is_ref = self.declared_as_reference(base + primary[2])
                if is_ref:
                    continue               # `r.*` is the handle itself
                a = type_args(t)
                if is_ref is False and a and a[0] in ('Box', 'Rc', 'Arc') and len(a[1]) == 1:
                    t = a[1][0]            # the payload of a handle or a Box
                    continue
                raise Unknown('`.*` of %s: a reference to a counted handle, or its payload?' % t)
            else:                          # a call or an index
                r = fn_return(t)
                if r is not None:
                    t = r
                    continue
                a = type_args(t)
                if a and ((a[0] == 'Array' and len(a[1]) == 2) or
                          (a[0] in ('ArrayList', 'Deque') and len(a[1]) == 1)):
                    t = a[1][0]            # `xs(i)`: the element of a sequence
                    continue
                raise Unknown('a call or an index into %s' % t)
        if t is None:
            if primary[0] != 'id':
                raise Unknown('a parenthesized receiver')
            t = self.hover(base + primary[2])
            if t is None:
                raise Unknown('no hover for `%s`' % primary[1])
            if kind_of(t):
                # The hover shows a reference binding's pointee, so the declaration says
                # whether the name IS the handle or a borrow of it.
                how = self.binding_kind(base + primary[2])
                if how == 'pattern':
                    raise Unknown('a pattern binding `%s`: borrowed or owned as its scrutinee is' % primary[1])
                site['through_borrow'] = (how == 'ref')
        return kind_of(t), t


def parenthesized_receiver(text, s, code):
    """True when the receiver of site `s` starts with `(` and has more after the
    matching `)` (brackets inside a literal do not count: `code` is the lexer's)."""
    i = s['lp'] + 1
    if i >= len(text) or text[i] != '(':
        return False
    j = match_close(text, i, code)
    return j >= 0 and text[j + 1:s['rp']].strip() != ''


# ---------------------------------------------------------------- the sweep
def sweep_file(path, make_lsp, dry_run, report):
    """Sweep one file. Returns True when its text changed. Appends (line, what, receiver,
    detail) to `report`: `what` is 'swept' (detail: the call it became), 'left' (detail: why;
    the run fails on one) or 'note' (a comment or prose: listed, never rewritten)."""
    text = open(path, encoding='utf-8').read()

    def line(off):
        return text.count('\n', 0, off) + 1

    sites, code = site_spans(text)
    others = other_code_mentions(text, code, sites)
    swept, left, notes = [], [], []
    lsp = classifier = None
    try:
        for s in sites:
            if s['kind'] == 'comment':
                notes.append((s, 'a comment: never rewritten'))
                continue
            if not s['code']:
                continue
            recv = s['recv'].strip()
            if not recv:
                left.append((s, 'an empty receiver'))
                continue
            if lsp is None:
                lsp = make_lsp()
                lsp.open(path, text)
                classifier = Classifier(lsp, path, text)
            try:
                kind, t = classifier.classify(s)
            except Unknown as e:
                s['why'] = str(e)
                left.append((s, s['why']))
                continue
            if kind:
                s['kind'] = kind
                swept.append(s)
            else:
                s['other'] = True
                left.append((s, '%s: %s' % (describe(t), t)))
        # Hover does not reach a template's `${..}` body, and a literal mirrors the call
        # next to it: both take the kind of a hovered code site with the same receiver
        # text — on the same line, or (a template body only) anywhere in the file when
        # every hovered site of that receiver agrees and no code site in the file has
        # that receiver with another type (one name can be two locals in two tests). A
        # literal keeps to its own line: a test's name is prose, not a mirror.
        same_line = {}
        in_file = {}
        typed_otherwise = set()
        for s in swept:
            recv = s['recv'].strip()
            same_line.setdefault(line(s['start']), {}).setdefault(recv, set()).add(s['kind'])
            in_file.setdefault(recv, set()).add(s['kind'])
        for s in sites:
            if s.get('other'):
                typed_otherwise.add(s['recv'].strip())
        for s in sites:
            if s['kind'] == 'comment' or (s['code'] and 'why' not in s):
                continue
            recv = s['recv'].strip()
            if not recv:
                notes.append((s, 'prose in a literal: never rewritten'))
                continue
            kinds = same_line.get(line(s['start']), {}).get(recv, set())
            if s['code']:
                if recv in typed_otherwise:
                    left.append((s, 'a template body: a code site in this file has `%s` of another type' % recv))
                    continue
                kinds = in_file.get(recv, set())
            if len(kinds) == 1 and classifier is not None:
                # One name can be another binding here: its own declaration says whether the
                # borrow reaches the handle through a reference, or whether it is a pattern's.
                primary, ops = split_postfix(recv)
                how = (classifier.binding_kind(s['lp'] + 1 + primary[2])
                       if primary[0] == 'id' and not ops else None)
                if how == 'pattern':
                    left.append((s, 'a pattern binding `%s`: borrowed or owned as its scrutinee is' % recv))
                    continue
                s['through_borrow'] = (how == 'ref')
            if len(kinds) == 1:
                # A copy: the set is shared by every site of that receiver.
                s['kind'] = set(kinds).pop()
                swept.append(s)
                if s['code']:
                    left = [l for l in left if l[0] is not s]
            elif s['code']:
                left.append((s, 'a template body: no hovered code site of that receiver in the file'))
            else:
                left.append((s, 'a literal: no hovered code site with that receiver on this line'))
    finally:
        if lsp is not None:
            lsp.close()
    edits = []
    for s in swept:
        # `ref_count(x)` -> `Rc.strong_count(&x)`: the name, then the borrow. A
        # receiver that opens with a parenthesized primary and goes on after it
        # (`(p).*`) takes the borrow around the whole of it: `&(p).*` is the
        # dereference of a borrow, not a borrow.
        whole = parenthesized_receiver(text, s, code)
        edits.append((s['start'], s['start'] + len(NAME), '%s.strong_count' % s['kind']))
        edits.append((s['lp'] + 1, s['lp'] + 1, '&(' if whole else '&'))
        if whole:
            edits.append((s['rp'], s['rp'], ')'))
        if s.get('through_borrow'):            # `r` is a borrow of the handle: `&r.*`
            edits.append((s['lp'] + 1 + len(s['recv'].rstrip()), s['lp'] + 1 + len(s['recv'].rstrip()), '.*'))
    new = text
    for start, end, rep in sorted(edits, reverse=True):
        new = new[:start] + rep + new[end:]
    for s in sorted(swept, key=lambda s: s['start']):
        report.append((line(s['start']), 'swept', s['recv'].strip()[:60],
                       '%s.strong_count(&%s%s)' % (s['kind'], s['recv'].strip(),
                                                   '.*' if s.get('through_borrow') else '')))
    for s, why in left:
        report.append((line(s['start']), 'left', s['recv'].strip()[:60], why))
    for s, why in notes:
        report.append((line(s['start']), 'note', s['recv'].strip()[:60], why))
    for o in others:
        report.append((line(o), 'note', '', 'the name in code, starting no call'))
    if new != text and not dry_run:
        open(path, 'w', encoding='utf-8').write(new)
    return new != text


def main():
    ap = argparse.ArgumentParser(description='Regenerate the ref_count -> strong_count sweep.')
    ap.add_argument('--yo', default='yo', help='a released `yo`, which still has the builtin (default: `yo` on PATH)')
    ap.add_argument('--std-path', help="the tree's std (default: <repo>/std)")
    ap.add_argument('--dry-run', '-n', action='store_true', help='report only; write nothing')
    ap.add_argument('--report', help='write the per-site report here (default: stderr)')
    ap.add_argument('paths', nargs='*', default=DEFAULT_PATHS, help='default: %s' % ' '.join(DEFAULT_PATHS))
    a = ap.parse_args()
    # The compiler runs with each swept file's directory as its cwd, so `--yo` is resolved here,
    # once, against the directory the sweep was started from.
    yo = a.yo if os.sep in a.yo else (shutil.which(a.yo) or a.yo)
    yo = os.path.abspath(yo)
    if not os.access(yo, os.X_OK):
        ap.error('--yo: not an executable file: %s' % yo)
    env = dict(os.environ)
    env['YO_STD'] = os.path.abspath(a.std_path or os.path.join(ROOT, 'std'))
    files = []
    for p in a.paths:
        full = p if os.path.isabs(p) else os.path.join(ROOT, p)
        if os.path.isfile(full):
            if SKIP_DIRS.isdisjoint(os.path.relpath(full, ROOT).split(os.sep)):
                files.append(full)
            continue
        for dp, dn, fn in os.walk(full):
            dn[:] = sorted(d for d in dn if d not in SKIP_DIRS)
            files.extend(os.path.join(dp, f) for f in sorted(fn) if f.endswith('.yo'))
    report = []             # (file, line, what, receiver, kind-or-reason)
    changed = set()
    for path in files:
        try:
            text = open(path, encoding='utf-8').read()
        except UnicodeDecodeError:
            continue
        if NAME not in text:
            continue
        rel = os.path.relpath(path, ROOT)
        before = len(report)
        t0 = time.time()

        def make_lsp(cwd=os.path.dirname(path)):
            return LSP(yo, cwd, env)

        here = []
        if sweep_file(path, make_lsp, a.dry_run, here):
            changed.add(rel)
        report.extend((rel,) + r for r in here)
        n_swept = sum(1 for r in here if r[1] == 'swept')
        n_left = sum(1 for r in here if r[1] == 'left')
        print('%s: %d swept, %d left, %d noted (%.0fs)' % (
            rel, n_swept, n_left, len(here) - n_swept - n_left, time.time() - t0), file=sys.stderr)
    out = open(a.report, 'w') if a.report else sys.stderr
    for rel, ln, what, recv, info in sorted(report):
        # a name that starts no call is reported bare: `ref_count`, not `ref_count()`
        site = NAME if info.startswith('the name in code') else '%s(%s)' % (NAME, recv)
        print('%s:%d: %s: %s %s' % (rel, ln, what, site, info), file=out)
    if a.report:
        out.close()
    n_swept = sum(1 for r in report if r[2] == 'swept')
    left = [r for r in report if r[2] == 'left']
    print('%s %d site(s) in %d file(s); %d site(s) left for hand editing; %d noted' % (
        'would sweep' if a.dry_run else 'swept', n_swept, len(changed), len(left),
        len(report) - n_swept - len(left)), file=sys.stderr)
    if left:
        print('LEFT: ' + ', '.join(sorted(set(r[0] for r in left))), file=sys.stderr)
    return 1 if left else 0


if __name__ == '__main__':
    sys.exit(main())
