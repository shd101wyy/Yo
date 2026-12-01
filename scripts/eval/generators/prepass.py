#!/usr/bin/env python3
"""The authorship eval's prepass (GENERATORS.md §9.3, stage E-a): rewrite the taught `gen` / `yield` surface into the eager shim (gen-shim.yo)
so that a released compiler can check and run it. Text-level, for eval tasks only:
  -> Impl(Iterator(Item := T))            becomes  -> ArrayList(T)
  gen(CAPS() => BODY)                      becomes  { mut(__out) := ArrayList(T).new(); __gen(&mut __out, CAPS(__g) => BODY); __out }
  yield(e)                                 becomes  __g.push(e)
  for(Box.new(e), ...)                     becomes  for(e, ...)        (a boxed recursive generator)
T is the item type of the nearest preceding `-> Impl(Iterator(Item := T))`.
Usage: prepass.py <in.yo> <out.yo>"""
import re, sys
src = open(sys.argv[1]).read()

def match_paren(s, i):
    """s[i] == '('; return the index just past its matching ')'."""
    depth = 0
    while i < len(s):
        c = s[i]
        if c in '"`':
            q = c; i += 1
            while s[i] != q: i += 2 if s[i] == '\\' else 1
        elif c == '/' and s[i:i+2] == '//': i = s.find('\n', i)
        elif c == '(': depth += 1
        elif c == ')':
            depth -= 1
            if depth == 0: return i + 1
        i += 1
    raise SystemExit("unbalanced parentheses")

out = ''; pos = 0; item = None
pat = re.compile(r'-> Impl\(Iterator\(Item := |(?<![A-Za-z0-9_.])gen\(')
while True:
    m = pat.search(src, pos)
    if not m: out += src[pos:]; break
    out += src[pos:m.start()]
    if m.group(0).startswith('->'):
        end = match_paren(src, m.start() + len('-> Impl'))
        item = src[m.end():end - 2].strip()
        out += f'-> ArrayList({item})'; pos = end
    else:
        end = match_paren(src, m.end() - 1)
        inner = src[m.end():end - 1]
        if item is None: raise SystemExit("gen( before any `-> Impl(Iterator(Item := T))`")
        inner2, n = re.subn(r'\(\)\s*=>', '(__g) =>', inner, count=1)
        if n != 1: raise SystemExit("gen( without a `() =>` closure")
        out += f'{{ mut(__out) := ArrayList({item}).new(); __gen(&mut __out, {inner2}); __out }}'; pos = end
out = re.sub(r'(?<![A-Za-z0-9_.])yield\(', '__g.push(', out)
# for(Box.new(e), ...) -> for(e, ...)
while True:
    m = re.search(r'for\(Box\.new\(', out)
    if not m: break
    end = match_paren(out, m.end() - 1)
    out = out[:m.start()] + 'for(' + out[m.end():end - 1] + out[end:]
out = out.replace('// ---- your code ----', '{ __gen } :: import("./gen-shim.yo");\n// ---- your code ----', 1)
open(sys.argv[2], 'w').write(out)
