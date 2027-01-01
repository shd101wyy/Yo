import re,glob,collections,sys
def split(s):
    out=[];d=0;c=''
    for ch in s:
        if ch in '([{':d+=1
        if ch in ')]}':d-=1
        if ch==',' and d==0: out.append(c.strip());c=''
        else: c+=ch
    if c.strip(): out.append(c.strip())
    return out
SC=re.compile(r'^(u8|i8|u16|i16|u32|i32|u64|i64|usize|isize|bool)$')
def cls(t):
    t=t.strip(); t=re.sub(r'^&(mut )?','',t).strip()
    if SC.match(t): return 'p1'
    m=re.match(r'^(ArrayList|Array)\((\w+)(,.*)?\)$',t)
    if m and SC.match(m.group(2)): return 'p1'
    if re.match(r'^\[\w+ *; *[\w()]+\]$',t): return 'p1'
    if t in('str','String','f64','f32','rune') or re.match(r'^(Option|Result|Tuple|\[|ArrayList|Array|Box|HashMap)',t): return 'p2 builtin'
    if t.startswith('*'): return 'raw pointer'
    if t=='Io' or 'JoinHandle' in t: return 'Io'
    if 'Fn(' in t or t.startswith('(fn') or t.startswith('Impl'): return 'closure/Impl'
    if t=='Allocator' : return 'Allocator'
    if t=='Self': return 'Self'
    return 'named'
tot=collections.Counter(); first=collections.Counter()
for a in sys.argv[1:]:
  for f in glob.glob(a,recursive=True):
    if f.endswith('.test.yo'): continue
    s=open(f).read(); s=re.sub(r'//[^\n]*','',s)
    for m in re.finditer(r'(\blaw\(\s*|\blogic\(\s*\(|\blemma\(\s*\(|\()fn\(',s):
        i=m.end();d=1;j=i
        while j<len(s) and d: d+=s[j] in'([{'; d-=s[j] in')]}'; j+=1
        ps=split(s[i:j-1])
        if not any(re.match(r'(requires|ensures)\(',p) for p in ps): continue
        if m.group(1).startswith(('logic','lemma')): tot['lemma']+=1; continue
        k='law ' if m.group(1).startswith('law') else ''
        gen=any(p.startswith('generic(') for p in ps)
        cs=set()
        for p in ps:
            if re.match(r'(requires|ensures|where|assumed|decreases|duck|generic)\(',p): continue
            p=re.sub(r'\?=.*','',p).strip()
            mm=re.match(r'^\(?\(?[\w() ]+?\)? *: *(.*?)\)?$',p,re.S)
            cs.add(cls(mm.group(1)) if mm else 'odd')
        if gen: cs.add('generic')
        cs.discard('p1')
        order=['raw pointer','Io','closure/Impl','Allocator','odd','generic','Self','named','p2 builtin']
        w=next((o for o in order if o in cs),'p1')
        tot[k+w]+=1
print(sum(tot.values()),dict(tot.most_common()))
