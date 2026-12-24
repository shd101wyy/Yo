#!/usr/bin/env python3
# Census of the shapes of written contract clauses (VERDICTS-136). A regular-expression
# count of clause text, not of proof difficulty.
#   python3 scripts/contract-shapes.py . src std tests/spec      (V=-v prints three examples per class)
import os, re, sys, collections
root = sys.argv[1]; dirs = sys.argv[2:]
CASTS = {'usize','isize','u8','u16','u32','u64','i8','i16','i32','i64','bool','char','f32','f64','int','uint','short','ushort','long','ulong','longlong','ulonglong'}
DISC = {'is_err','is_ok','is_some','is_none'}
LEN = {'len','is_empty','__yo_slice_len','capacity'}
def strip_comments(s):
    out=[];i=0;n=len(s)
    while i<n:
        c=s[i]
        if c=='"':
            j=i+1
            while j<n and s[j]!='"':
                j+= 2 if s[j]=='\\' else 1
            out.append('""'); i=j+1; continue
        if c=='/' and i+1<n and s[i+1]=='/':
            while i<n and s[i]!='\n': i+=1
            continue
        out.append(c); i+=1
    return ''.join(out)
def clauses(src, kw):
    for m in re.finditer(r'(?<![A-Za-z0-9_.])'+kw+r'\(', src):
        i=m.end(); d=1; start=i; parts=[]
        while i<len(src) and d>0:
            c=src[i]
            if c in '([{': d+=1
            elif c in ')]}':
                d-=1
                if d==0: parts.append(src[start:i]); break
            elif c==',' and d==1:
                parts.append(src[start:i]); start=i+1
            i+=1
        for p in parts:
            p=' '.join(p.split())
            if p: yield p
def classify(c):
    f=set()
    if re.search(r'\b(forall|exists)\(',c) or '==>' in c: f.add('quant')
    if re.search(r'\bmatch\(',c): f.add('match')
    if 'old(' in c: f.add('old')
    calls=[m.group(1) for m in re.finditer(r'([A-Za-z_][A-Za-z0-9_]*)\(',c)]
    if any(x[0].isupper() for x in calls): f.add('match')
    if any(x in ('unsafe','addr_of','address_of') for x in calls): f.add('raw')
    calls=[x for x in calls if not x[0].isupper() and x not in ('unsafe','addr_of','address_of')]
    other=[x for x in calls if x not in CASTS and x not in DISC and x not in LEN and x not in ('old','match','forall','exists','cond')]
    if any(x in DISC for x in calls): f.add('disc')
    if any(x in LEN for x in calls): f.add('len')
    if other: f.add('call')
    if re.search(r'(?<![=!<>|&])[*/%](?!=)',c.replace('.*','')) : f.add('nonlin?')
    if re.search(r'<<|>>|(?<!&)&(?!&)(?=\s)|(?<!\|)\|(?!\|)|\^',c): f.add('bits')
    if re.search(r'[<>]=?|==|!=',c): f.add('cmp')
    if c.strip()=='true': f.add('true')
    return f, other
def bucket(f):
    if 'true' in f: return '0 literal true'
    if 'quant' in f: return '6 quantifier or ==>'
    if 'raw' in f: return '7 raw pointer or unsafe expression'
    if 'call' in f: return '5 calls another function (congruence + callee contract)'
    if 'bits' in f or 'nonlin?' in f: return '4 product, division, remainder or bit operation'
    if 'match' in f: return '3 match on a constructor, arithmetic inside'
    if 'disc' in f: return '2 constructor test (is_ok/is_err/is_some/is_none) with comparisons'
    if 'cmp' in f or True:
        return '1 comparisons and boolean structure over places, len, casts, old'
for kw in ('ensures','requires','invariant'):
    for d in dirs:
        cnt=collections.Counter(); tot=0; oth=collections.Counter(); ex={}
        for dp,_,fs in os.walk(os.path.join(root,d)):
            for fn in fs:
                if not fn.endswith('.yo') or fn.endswith('.test.yo'): continue
                src=strip_comments(open(os.path.join(dp,fn),encoding='utf-8',errors='replace').read())
                for c in clauses(src,kw):
                    if kw=='requires' and c=='""': continue
                    f,o=classify(c); b=bucket(f); cnt[b]+=1; tot+=1
                    ex.setdefault(b,[])
                    if len(ex[b])<3: ex[b].append(c[:110])
                    for x in set(o): oth[x]+=1
        print(f'== {kw} in {d}: {tot} clauses')
        for b in sorted(cnt):
            print(f'  {cnt[b]:5d} {100*cnt[b]/max(tot,1):5.1f}%  {b}')
            if '-v' in os.environ.get('V',''):
                for e in ex[b]: print('          e.g.',e)
        if oth: print('   top callees in class 5:', ', '.join(f'{k}:{v}' for k,v in oth.most_common(14)))
