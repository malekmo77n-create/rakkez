import json,random,collections,os,sys
H=os.path.dirname(os.path.abspath(__file__))+'/'
B=H
sys.path.insert(0,H)
import vocab
def pages(f):
    o=[]
    for r in open(B+f).read().strip().split(','):
        a=r.split('-');o+=range(int(a[0]),int(a[-1])+1)
    return o
S={'so':(['so1','so2'],'skeep.txt'),'sc':(['sc1','sc2'],'sckeep.txt'),'en':(['en'],'ekeep.txt'),'ar':(['ar'],'keep.txt')}
out=H+'../../assets/quiz/';os.makedirs(out,exist_ok=True)
err=0;tot=0
for sid,(fs,kf) in S.items():
    K=pages(kf);idx={p:i+1 for i,p in enumerate(K)};random.seed(7)
    L=[];seen=set()
    def E(*a):
        global err;err+=1;print(sid,*a)
    for f in fs:
      for n,l in enumerate(open(H+f'{f}.txt',encoding='utf8'),1):
        l=l.rstrip('\n')
        if not l.strip():continue
        c=[x.strip() for x in l.split('|')]
        k=c[0]
        if k=='L':
            a,b=int(c[3]),int(c[4]); ps=[idx[p] for p in K if a<=p<=b]
            L.append(dict(id=f'{sid}{len(L)+1}',unit=c[1],title=c[2],**{'from':ps[0],'to':ps[-1]},q=[],_=(a,b)));continue
        imp=k.endswith('*');t=k[0]
        while len(c)>1 and c[-1]=='' :c.pop()
        p=int(c[1]);cur=L[-1]
        if p not in idx:E(f,n,'page not kept',p); near=[x for x in K if x<=p]; p=near[-1]
        if not cur['_'][0]<=p<=cur['_'][1]:E(f,n,'page outside lesson',p,cur['_'])
        key=(cur['id'],c[2])
        if key in seen:E(f,n,'dup',c[2])
        seen.add(key)
        q=dict(t=t,q=c[2],p=idx[p]) 
        if imp:q['k']=1
        if t=='m':
            o=c[3:7]
            if len(o)!=4 or len(set(o))!=4 or len(c)>8:E(f,n,'options',l)
            r=o[:];random.shuffle(r);q['o']=r;q['a']=r.index(o[0]); w=c[7] if len(c)>7 else ''
        elif t=='t':
            if c[3] not in '01' or len(c)>5:E(f,n,'tf',l)
            q['a']=int(c[3]);w=c[4] if len(c)>4 else ''
        elif t=='e':
            if len(c)!=5:E(f,n,'essay',l)
            q['m']=c[3];q['s']=[x.strip() for x in c[4].split(';')];w=''
        else:E(f,n,'type',l)
        if w:q['w']=w
        cur['q'].append(q)
    for x in L:x.pop('_')
    if sid in ('ar','en'):
        for n,(T,Q) in vocab.build(sid).items():
            x=L[n-1]
            for q in Q:
                q['p']=idx[q['p']]
                if not x['from']<=q['p']<=x['to']:E('vocab page',n,q['p'],x['to'])
                if len(set(q['o']))!=4:E('vocab options',n,q)
            x['v']=T;x['vq']=Q
    json.dump(dict(pages=len(K),lessons=L),open(out+sid+'.json','w',encoding='utf8'),ensure_ascii=False,separators=(',',':'))
    n=sum(len(x['q']) for x in L);tot+=n
    ct=collections.Counter(q['t'] for x in L for q in x['q'])
    tf=collections.Counter(q['a'] for x in L for q in x['q'] if q['t']=='t')
    print(sid,len(K),'lessons',len(L),'q',n,dict(ct),'imp',sum('k' in q for x in L for q in x['q']),'tf',dict(tf),'min/lesson',min(len(x['q']) for x in L),os.path.getsize(out+sid+'.json'))
    print('  ',[ (x['from'],x['to'],len(x['q'])) for x in L])
print('total',tot,'errors',err)
