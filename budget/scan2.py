import re,glob,os
forb=['addTransactionPage','objectivesListPage','addObjectivePage','objectivePage','editObjectivesPage','categoryIcon','selectCategoryImage','addCategoryPage','categoryEntry','settings.dart','defaultPreferences']
L='A-Za-z\u00c0-\u1ef9'
rx=re.compile(r"^(['\"])([^'\"$\\]*[ "+L+r"]{3,})\1\s*[,)]?\s*$")
rx2=re.compile(r"[\u00c0-\u1ef9]")
out=[]
for f in sorted(glob.glob('lib/**/*.dart',recursive=True)):
    b=os.path.basename(f)
    if b.startswith('v2_') or any(x in b for x in forb) or b in('debugPage.dart','aboutPage.dart') : continue
    for i,l in enumerate(open(f,encoding='utf-8')):
        s=l.strip()
        if s.startswith('//') or s.startswith('import '): continue
        if rx.match(s) and ' ' in s and not s.startswith(("'package","\"package")): out.append((f[4:],i+1,s[:110],'STANDALONE'))
        elif rx2.search(s) and '.tr(' not in s: out.append((f[4:],i+1,s[:110],'VI'))
open('scan2.txt','w',encoding='utf-8').write('\n'.join('%s %d %s %s'%o for o in out))
print(len(out))
