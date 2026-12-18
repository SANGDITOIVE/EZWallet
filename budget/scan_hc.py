import re,glob,os,sys
forb=['addTransactionPage','objectivesListPage','addObjectivePage','objectivePage','editObjectivesPage','categoryIcon','selectCategoryImage','addCategoryPage','categoryEntry','settings.dart','defaultPreferences']
L='A-Za-z\u00c0-\u1ef9'
rx=re.compile(r"(Text\(|text:|title:|description:|label:|hintText:|tooltip:|subtitle:|labelText:|Snackbar\(|message:|placeholder:)\s*(const\s+)?(['\"])([^'\"]*["+L+r"]{2}[^'\"]*)\3(?!\.tr)")
n=0
for f in sorted(glob.glob('lib/**/*.dart',recursive=True)):
    b=os.path.basename(f)
    if b.startswith('v2_') or 'v2_' in f or b in forb or b in [x for x in forb]: continue
    if any(x in b for x in forb): continue
    for i,l in enumerate(open(f,encoding='utf-8')):
        s=l.strip()
        if s.startswith('//') or s.startswith('import ') or '.tr(' in s: continue
        m=rx.search(s)
        if m: n+=1; print(f[4:],i+1,s[:120])
print(n)
