import random,re
import os
D=os.path.dirname(os.path.abspath(__file__))+'/'
def norm(s):
    s=re.sub('[\u064B-\u0652\u0640]','',s)
    return re.sub('[أإآ]','ا',s).replace('ى','ي').replace('ة','ه').replace('ؤ','و').replace('ئ','ي')
STOP={'من','على','عن','او','غير','في','دون','ذو','لا','له'}
def stems(s):
    o=set()
    for w in re.findall('[\u0621-\u064A]+',norm(s)):
        if w in STOP: continue
        if w[0]=='و' and len(w)>4: w=w[1:]
        if w.startswith('ال') and len(w)>4: w=w[2:]
        w=w.rstrip('ا') if len(w)>3 else w
        if w[0] in 'يتنمبا' and len(w)>4: o.add(w[1:4])
        o.add(w[:3])
    return o
# معاني متقاربة ما ينفعش تيجي مع بعض في نفس السؤال
GROUPS=['يظهر تظهر الظاهرة وضح تتضح','قوي متين راسخ محكم يعزز يدعم تقوية تعزيز تنشيط شدة','حكيم صائب سديد الصحيحة سليم','اصول جذور اساس قواعد دعائم','شامخ عظيم مجيد عالي شريف شرف سامي نبيل محمود مروءة','خفي مستتر كامن يخفون','اهداف غايات مقاصد هدف وظيفة غرض','يختلف مختلفة متنوع يتعارض تعارض','يمحو يزيل ازالة محو تزول يبدد','يفسد باطل كذب خادع زائف وهمي','الملل الضجر شدة ضيق عابس','ازدهار تقدم نمو سبق يتصدر','متميز مبتكر فريد ابداع ابتكار متفرد تميز ثقة','مدح مكارم فضائل محامد مفاخر تباهي','بخيل ممسك','يعطي منح عطاء قدم اعطى','مشتت مرتبك متحير محبط منزعج متوتر مندهش مصدوم مضغوط حزين مزعج','جدال صراع نزاع مناظرة يجادل تحد شك','يغير يعدل يخصص يحول يضبط يحسن يطور يعزز يدعم يقوي','متطور عصري رائد حديث راقي فاخر انيق','مثالي فعال فريد مميز ملائم مناسب محدد عملي','خيالي افتراضي غير حقيقي شعبية رمزية واقعية سردية','يميز يلاحظ يدرك يفهم يتعرف','تعليق تنبيه اشعار تذكير توصية رسالة رسائل','نمط نموذج مخطط تصميم تنسيق رسومات صورة','بالتاكيد كلي بالكامل','فوري سريع حالا الفور','صلة رابطة صديق رفيق اخ','مرح داعم مساند لطيف مهتم مراع محترم اجتماعي','صعب قاس مزعج غريب جاد','عزيمة اصرار شجاعة ارادة همة اقدام','يؤلف يبتكر يولد يعيد','لامع متلالئ مضيء','يشتت يهدر يضيع','ارشاد هداية','يتصف اتصاف','تدقيق امعان ادراك فطنة وعي يفهم ذكي','برهان دليل ادلة حجة','عنصر موهبة قدرات','طريق سبل منهج','اتبع ينقاد','جديد حديث','يتجنب يتجاهل','يساعد ينجد','ادب مهذب سام','تعجل تسرع اندفاع ارتجال','طمانينة هدوء الفه راحة','تفاهم رفق رقة ترقيق حفظ رعاية','ميل رغبات اهواء تعصب تشدد','شجاعة اقدام شهامة نبل كريم','حاجات مكاسب منافع ارزاق اغراض','رذائل دناءة خسة نقائص مثالب حقير وضيع متدن']
G=[stems(g) for g in GROUPS]
def clash(a,b):
    A,B=stems(a),stems(b)
    if A&B: return True
    return any(A&g and B&g for g in G)
def parse(f,ar):
    L={};cur=None;pg=0
    for l in open(D+f,encoding='utf8'):
        c=l.rstrip('\n').split('|')
        if c[0]=='L': cur=L.setdefault(int(c[1]),[])
        elif c[0]=='p' and len(c)==2: pg=int(c[1])
        elif c[0]=='s' and len(c)==2: cur.append((pg,['#',c[1]]))
        elif c[0]:
            if ar: assert len(c)==4,l
            else:
                assert len(c) in (3,5) and c[2] in 'nvadcex',l
                c+=['']*(5-len(c))
            assert c[1] or c[3],l
            cur.append((pg,c))
    return L
def kind(w):
    w=norm(w).split()[0]
    if w[0] in 'يتن' and not w.endswith(('ه','ا')) : return 'v'
    if w.startswith('ال'): return 'd'
    if w.endswith('ا'): return 'acc'
    return 'n'
def build(sid):
    ar=sid=='ar'; L=parse(sid+'_voc.txt',ar); rnd=random.Random(11)
    allr=[c for r in L.values() for _,c in r if c[0]!='#' and c[1]]; out={}
    def opts(ans,pool,forbid,first=None):
        o=[ans]+([first] if first else [])
        pool=list(pool);rnd.shuffle(pool)
        k=kind(ans); pool.sort(key=lambda x:kind(x)!=k)
        for x in pool:
            if len(o)==4:break
            if any(clash(x,y) for y in o+forbid):continue
            o.append(x)
        assert len(o)==4,(ans,o)
        return o
    def eopts(ans,first,pool,forbid):
        o=[ans]+([first] if first else []);pool=list(dict.fromkeys(pool));rnd.shuffle(pool)
        for x in pool+['ancient','silent','empty','early','to borrow'][:4]:
            if len(o)==4:break
            if x in o or x in forbid: continue
            o.append(x)
        assert len(o)==4,(ans,o)
        return o
    for n,rows in L.items():
        T=[];Q=[];seen=set()
        def add(p,q,o,w=''):
            if q in seen: return
            seen.add(q)
            r=o[:];rnd.shuffle(r); d=dict(t='m',q=q,p=p,o=r,a=r.index(o[0]),r=len(T)-1)
            if w:d['w']=w
            Q.append(d)
        for p,c in rows:
            if c[0]=='#': T.append(c);continue
            if ar:
                w,m,a,j=c
                jl=('الجمع: ' if j[0]=='ج' else 'المفرد: ')+j[2:] if j else ''
                T.append([w,m,a,jl])
                full='، '.join(x for x in ['المعنى: '+m if m else '','المضاد: '+a if a else '',jl] if x)
                if m: add(p,f'معنى «{w}»',opts(m,[r[1] for r in allr if r[0]!=w],[a] if a else [], a or None),full)
                if a: add(p,f'مضاد «{w}»',opts(a,[r[2] for r in allr if r[0]!=w and r[2]],[m],m),full)
                if j:
                    pool=[r[3][2:] for r in allr if r[0]!=w and r[3] and r[3][0]==j[0]]
                    add(p,('جمع' if j[0]=='ج' else 'مفرد')+f' «{w}»',opts(j[2:],pool,[]),full)
            else:
                w,m,k,y,z=c; T.append([w,m,y,z] if y or z else [w,m])
                pool=[r[1] for r in allr if r[0]!=w and (r[2]==k or k=='x')]
                full=' / '.join(x for x in [('Synonym: '+y) if y else '',('Antonym: '+z) if z else ''] if x)
                add(p,f'The meaning of "{w}" is ...',opts(m,pool,[]),full)
                # مرادف ومضاد: الاختيارات التانية من كلمات بعيدة في المعنى
                if y:
                    P=[r[3].split(' / ')[0] for r in allr if r[0]!=w and r[3] and r[2]==k and not clash(r[1],m) and r[3]!=y and r[4]!=y and not (w=='strengthen' and r[3]=='develop')]
                    add(p,f'The synonym of "{w}" is ...',eopts(y.split(' / ')[0],z.split(' / ')[0],P,[w]+y.split(' / ')+z.split(' / ')),full)
                if z:
                    P=[r[4].split(' / ')[0] for r in allr if r[0]!=w and r[4] and r[2]==k and not clash(r[1],m) and r[4]!=z]
                    add(p,f'The antonym of "{w}" is ...',eopts(z.split(' / ')[0],y.split(' / ')[0],P,[w]+y.split(' / ')+z.split(' / ')),full)
        out[n]=(T,Q)
    return out
if __name__=='__main__':
    for s in('ar','en'):
        b=build(s);print(s,sum(len(t) for t,_ in b.values()),sum(len(q) for _,q in b.values()))
        for n,(t,q) in b.items():
            for x in q: print(n,x['q'],'✓',x['o'][x['a']],'✗',' ؛ '.join(o for i,o in enumerate(x['o']) if i!=x['a']))
