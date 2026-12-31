import sys,re
sys.argv=[sys.argv[0],sys.argv[1],'/dev/shm'] if len(sys.argv)<3 else sys.argv
src=open('gen.py').read().split('# C: the house')[0]
exec(src)
F='Baloo Bhaijaan 2'
star=lambda x,y,r,c:f'<path d="M{x} {y-r}Q{x} {y} {x+r} {y}Q{x} {y} {x} {y+r}Q{x} {y} {x-r} {y}Q{x} {y} {x} {y-r}Z" fill="{c}"/>'
NIGHT='#1F2C4C'; CREAM='#FFF6E3'; AMB='#FFC857'; RED='#FF8A73'
IC.update({'back':'<path d="M5 12h14M13 6l6 6-6 6"/>','backl':'<path d="M19 12H5M11 6l-6 6 6 6"/>','chev':'<path d="M14.5 6 8.5 12l6 6"/>','globe':'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c5 5 5 12 0 17-5-5-5-12 0-17"/>','theme':'<circle cx="12" cy="12" r="8.5"/><path d="M12 3.5v17M15 5v14M18 7v10"/>','wave':'<path d="M4 10v4M8 7v10M12 4v16M16 8v8M20 10v4"/>','move':'<path d="M3 12h4l3-7 4 14 3-7h4"/>','pip':'<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M13 13h5v3h-5z"/>','lock':'<path d="M12 3l7.5 3v5.5c0 4.5-3 7.5-7.5 9.5-4.500-2-7.500-5-7.500-9.500V6Z"/><path d="M9 12l2 2 4-4"/>','user':'<circle cx="12" cy="8" r="3.800"/><path d="M5 20c0-8 14-8 14 0"/>','trash':'<path d="M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13"/>','eye':'<path d="M2.500 12c5-8.500 14-8.500 19 0-5 8.500-14 8.500-19 0Z"/><circle cx="12" cy="12" r="2.800"/>','phone':'<rect x="7" y="3" width="10" height="18" rx="2.500"/><path d="M11 18h2"/>','mute':'<path d="M4 10v4h3.500L12 18V6L7.500 10Z"/><path d="M16 10l4 4M20 10l-4 4"/>'})
class T: pass
day=T(); day.__dict__=dict(sky='#BFE4F3',ink=INK,sub='#3A4A6B',pill='#FFFFFF',body=CREAM,roof='#F2715A',baby='#FFD97A',babyf='#F0B94A',par='#9ADBCB',parf='#6DBFAC',g1='#7CC29A',g2='#5FAE83',pri=INK,prit=CREAM,sec='#FFFFFF',sect=INK,off='#D9D3C6',offf='#C7C0B1',card='#FFFFFF',seg='#E3F1F7')
ngt=T(); ngt.__dict__=dict(sky='#1B2748',ink=CREAM,sub='#C9D3EA',pill='#31416A',body='#D8C7A3',roof='#B9503F',baby='#E8BE62',babyf='#CD9F45',par='#74B8A8',parf='#569989',g1='#2F5A56',g2='#264A49',pri=AMB,prit=INK,sec='#31416A',sect=CREAM,off='#4A5677',offf='#3E4A6A',card='#283760',seg='#1B2748')
def phone(x,y,c=INK): return f'<rect x="{x}" y="{y}" width="24" height="42" rx="6" fill="{c}"/><circle cx="{x+12}" cy="{y+10}" r="4" fill="#fff"/><path d="M{x-4} {y+46}h32" stroke="{c}" stroke-width="7" stroke-linecap="round"/>'
def cot(dx,y,ph=True):
    s=.95; b=y+62
    return baby(112+dx,b,s,wrap='#FFFFFF')+crib(50+dx,b+12,126,62,'#FFFFFF',CREAM)+(phone(188+dx,y+96) if ph else '')
def house(t,lit=True,link=None,dx=0,cot_=True):
    bc,bf=(t.baby,t.babyf) if lit else (t.off,t.offf)
    o=f'<path d="M22 268 195 204 368 268Z" fill="{t.roof}" stroke="{t.roof}" stroke-width="22" stroke-linejoin="round"/><rect x="34" y="264" width="322" height="506" rx="14" fill="{t.body}"/>'
    for y,c,f in ((278,bc,bf),(522,t.par,t.parf)):
        o+=f'<rect x="48" y="{y}" width="294" height="230" rx="18" fill="{c}"/><path d="M48 {y+178}H342V{y+212}a18 18 0 0 1-18 18H66a18 18 0 0 1-18-18Z" fill="{f}"/>'
    if lit: o+=cot(dx*.77,316)
    o+=parent(130+dx,662,1.12)
    if link=='ok': o+=f'<path d="M200 470V500Q200 514 214 514H272Q286 514 286 528V636" stroke="{INK}" stroke-width="5" stroke-dasharray="1 13" stroke-linecap="round"/>'
    if link=='bad': o+=f'<path d="M200 470V500Q200 514 214 514H222M286 556V636" stroke="{INK}" stroke-width="5" stroke-dasharray="1 13" stroke-linecap="round"/><circle cx="260" cy="514" r="28" fill="#C9432F"/><path d="M250 504l20 20M270 504l-20 20" stroke="#fff" stroke-width="5" stroke-linecap="round"/>'
    if link: o+=f'<rect x="274" y="646" width="24" height="42" rx="6" fill="{INK}"/><rect x="278" y="651" width="16" height="30" rx="3" fill="#FFF3C9"/>'
    return o
def hills(t,y=742): return f'<path d="M-10 {y}Q90 {y-34} 200 {y-12}T400 {y-26}V850H-10Z" fill="{t.g1}"/><path d="M-10 {y+48}Q120 {y+20} 400 {y+42}V850H-10Z" fill="{t.g2}"/>'
def stars(t): return '' if t is day else ''.join(star(x,y,r,'#FFE9A8') for x,y,r in((40,216,6),(92,232,4),(300,190,4),(24,300,4),(376,330,5)))
def bk(t,en=False):
    x=24 if en else 318
    return btn('Back' if en else 'رجوع',x,56,48,48,f'border-radius:24px;background:{t.pill};',icon('backl' if en else 'back',24,t.ink))
def pri(s,y,t): return f'<button style="position:absolute;left:24px;top:{y}px;width:342px;height:56px;border-radius:28px;background:{t.pri};color:{t.prit};font-size:17px;font-weight:600">{s}</button>'
def sec(s,y,t): return f'<button style="position:absolute;left:24px;top:{y}px;width:342px;height:56px;border-radius:28px;background:{t.sec};color:{t.sect};font-size:17px;font-weight:600">{s}</button>'
names=[]
def P(n,title,t,inner,bg=None,en=False):
    names.append((n,title)); h=root(bg or t.sky,inner,t.ink)
    if en: h=h.replace('dir="rtl"','dir="ltr"',1)
    page(n,title,F,h)
def role(n,title,t,en=False):
    al='left' if en else 'right'; dx=130 if en else 0; tx=66 if en else 176
    L=dict(q='Where will this phone be?',b='Baby phone',bl='Put it by the cot',p='Parent phone',pl='See and hear your baby',lg='العربية',s='Settings',n='Nunu') if en else dict(q='أين سيكون هذا الهاتف؟',b='هاتف الطفل',bl='ضعه بجانب السرير',p='هاتف الوالدين',pl='شاهد واسمع طفلك',lg='English',s='الإعدادات',n='نونو')
    sx,lx,nx=(318,206,24) if en else (24,82,246)
    o=svg(stars(t)+moon(332 if not en else 58,212,26)+hills(t)+house(t,dx=dx-0))
    o+=txt(L['n'],nx,56,120,34,t.ink,F,700,al,1.3)+btn(L['s'],sx,56,48,48,f'border-radius:24px;background:{t.pill};',icon('set',24,t.ink))
    o+=f'<button style="position:absolute;left:{lx}px;top:56px;width:102px;height:48px;border-radius:24px;background:{t.pill};color:{t.ink};font-size:16px;font-weight:500">{L["lg"]}</button>'
    o+=txt(L['q'],24,120,342,26,t.ink,F,700,al,1.4)
    for a,b,y in((L['b'],L['bl'],278),(L['p'],L['pl'],522)):
        o+=btn(f'{a}. {b}',48,y,294,230,'border-radius:18px;')
        o+=txt(a,66,y+12,258,23,INK,F,700,al,1.4)+txt(b,66,y+45,258,14,INK,None,500,al,1.5)
    P(n,title,t,o,en=en)
role('Main','اختيار الهاتف',day); role('RoleNight','اختيار الهاتف، مظهر داكن',ngt); role('RoleEnglish','Choose phone, English',day,True)
def scene(t,lit,link,extra=''):
    return svg(stars(t)+extra+hills(t,470)+f'<g transform="translate(66 -6) scale(.66)">{house(t,lit,link)}</g>')+f'<div style="position:absolute;left:0;top:506px;width:390px;height:338px;background:{t.g2}"></div>'
def find(n,title,t,lit,link,h1,sub,p,s,m):
    o=scene(t,lit,link,m)+bk(t)+txt(h1,24,528,342,27,'#FFFFFF' if t is ngt else '#12231C',F,700,'center',1.4)+txt(sub,40,572,310,16,'#FFFFFF' if t is ngt else '#12231C',None,500,'center',1.6)
    if p:o+=pri(p,662,t)
    o+=sec(s,734,t)
    P(n,title,t,o)
day.g2='#7CC29A'
aw=lambda x,y,r:moon(x,y,r,'awake')
find('Searching','البحث',day,False,None,'نبحث عن هاتف الطفل','افتح نونو على هاتف الطفل واختر «هاتف الطفل»',None,'رمز QR',aw(70,104,26)+arcs(70,104,(42,56,70),'#F0A81E',5,5,55))
find('Nearby','هاتف واحد',day,True,'ok','iPhone 13','جاهز على نفس الشبكة','اتصال','رمز QR',aw(70,104,26))
find('Unreachable','تعذّر الوصول',day,True,'bad','تعذّر الوصول','تأكّد أن الهاتفين على شبكة Wi-Fi نفسها','حاول مرة أخرى','رمز QR',moon(70,104,26))
def rowp(y,nm,st,ok,t):
    b=f'<button style="position:absolute;left:36px;top:{y+16}px;width:92px;height:48px;border-radius:24px;background:{t.pri};color:{t.prit};font-size:15px;font-weight:600">اتصال</button>' if ok else ''
    c=t.ink if ok else '#5C6A85'
    return f'<div style="position:absolute;left:24px;top:{y}px;width:342px;height:80px;border-radius:24px;background:{t.card}"></div>'+b+f'<div style="position:absolute;left:318px;top:{y+27}px">{icon("phone",26,c)}</div>'+txt(nm,150,y+14,156,17,c,None,600,'right',1.5)+txt(st,150,y+41,156,14,c,None,500,'right',1.5)
P('NearbyMany','عدة هواتف',day,scene(day,True,None,aw(70,104,26))+bk(day)+txt('هواتف قريبة',24,506,342,25,'#12231C',F,700,'right',1.4)+rowp(552,'iPhone 13','جاهز',1,day)+rowp(642,'Galaxy A54','مشغول',0,day)+sec('رمز QR',754,day))
import random
random.seed(7)
def qr(x,y,s):
    n=25;u=s/n;o=''
    fin=lambda i,j:(i<8 and j<8)or(i>16 and j<8)or(i<8 and j>16)
    for i in range(n):
        for j in range(n):
            if not fin(i,j) and random.random()<.48:o+=f'M{x+i*u:.1f} {y+j*u:.1f}h{u:.2f}v{u:.2f}h-{u:.2f}Z'
    q=f'<path d="{o}" fill="{INK}"/>'
    for i,j in((0,0),(18,0),(0,18)): q+=f'<rect x="{x+(i+.5)*u:.1f}" y="{y+(j+.5)*u:.1f}" width="{6*u:.1f}" height="{6*u:.1f}" rx="{1.6*u:.1f}" stroke="{INK}" stroke-width="{u:.1f}"/><rect x="{x+(i+2)*u:.1f}" y="{y+(j+2)*u:.1f}" width="{3*u:.1f}" height="{3*u:.1f}" rx="{.8*u:.1f}" fill="{INK}"/>'
    return q
def hill(y,h=None,c=NIGHT,edge=None):
    e=f'<path d="M0 {y+34}Q195 {y-34} 390 {y+34}" stroke="{edge}" stroke-width="4"/>' if edge else ''
    return f'<path d="M0 {y+34}Q195 {y-34} 390 {y+34}V844H0Z" fill="{c}"/>{e}'
P('Scan','مسح الرمز',ngt,svg(f'<rect x="85" y="210" width="220" height="300" rx="30" fill="#0E1730"/><rect x="105" y="256" width="180" height="180" rx="18" fill="#fff"/>{qr(119,270,152)}<rect x="79" y="230" width="232" height="232" rx="36" stroke="{AMB}" stroke-width="6" stroke-dasharray="96 121" stroke-dashoffset="40" stroke-linecap="round"/>'+hill(640)+aw(195,640,24))+bk(ngt)+txt('وجّه الكاميرا نحو الرمز على هاتف الطفل',45,690,300,23,CREAM,F,700,'center',1.45),bg='#3A3F4C')
SM='#FFCE66'
def mface(kind,x=195,y=702,r=24):
    s=r/60
    c={'sleep':'#E3B04B','cry':'#FFC857','lost':'#8791A8','wait':'#C9B98F'}[kind]
    e={'sleep':'<path d="M-26-4q9 10 18 0M8-4q9 10 18 0M-7 18q7 6 14 0"/>','cry':'<path d="M-26-10l14 8-14 8M26-10l-14 8 14 8"/><ellipse cy="24" rx="12" ry="14" fill="#24324F"/>','lost':'<path d="M-24-10l12 12M-12-10l-12 12M12-10l12 12M24-10l-12 12M-10 26q10-10 20 0"/>','wait':'<path d="M-24-2h14M10-2h14M-8 20h16"/>'}[kind]
    return f'<g transform="translate({x} {y}) scale({s:.3f})"><circle r="66" fill="{NIGHT}"/><circle r="60" fill="{c}"/><g stroke="#24324F" stroke-width="6" stroke-linecap="round" stroke-linejoin="round">{e}</g></g>'
def snd(n,c,x=195,y=702):
    rs=(38,52,66,80)[:n]; return arcs(x,y,rs,c,5,-62,-24)+arcs(x,y,rs,c,5,-62,-24,-1)
def stat(word,c=CREAM,time=True,bat=True,y=798):
    return f'<div style="position:absolute;left:0;width:390px;top:{y}px;display:flex;gap:16px;justify-content:center;align-items:center;font-size:14px;color:#D5DCEC;font-variant-numeric:tabular-nums"><span style="font-weight:700;font-size:17px;color:{c};font-family:\'{F}\',\'Readex Pro\',sans-serif">{word}</span>'+('<span>1:24:07</span>' if time else '')+(f'<span style="display:flex;gap:5px;align-items:center" dir="ltr">78%{icon("bat",18,"#D5DCEC",2)}</span>' if bat else '')+'</div>'
def ctr(on=(1,0,1),y=732,op=1,mute=False):
    o=''
    for (k,l),x,a in zip([('night','الوضع الليلي'),('flash','الفلاش'),('mute' if mute else 'sound','الصوت')],(70,165,260),on):
        o+=btn(l,x,y,60,60,f'border-radius:30px;box-sizing:border-box;background:#2C3B62;border:2.5px solid {AMB if a else "#2C3B62"};opacity:{op};',icon(k,27,AMB if a else CREAM))
    return o
dim=lambda a:f'<div style="position:absolute;inset:0;background:rgba(13,20,40,{a})"></div>'
X=btn('إغلاق',24,56,48,48,f'border-radius:24px;background:{NIGHT};',icon('x',24,CREAM))
def live(n,title,face,word,wc=CREAM,arc=0,edge=None,veil=0,on=(1,0,1),op=1,bat=True,extra='',mute=False):
    P(n,title,ngt,feed()+(dim(veil) if veil else '')+svg(hill(712,edge=edge)+snd(arc,AMB)+mface(face))+btn('سجل الليلة',171,678,48,48,'border-radius:24px;')+X+ctr(on,op=op,mute=mute)+stat(word,wc,True,bat)+extra,bg='#000')
live('Live','هادئ','sleep','هادئ',arc=1)
live('LiveCrying','بكاء','cry','بكاء',AMB,4,AMB)
P('LiveCleanCrying','بكاء والأدوات مخفية',ngt,feed()+svg(snd(4,AMB,195,800)+mface('cry',195,800,26)),bg='#000')
bar=f'<div style="position:absolute;left:36px;top:600px;width:318px;height:56px;border-radius:28px;background:{NIGHT};display:flex;align-items:center;gap:12px;padding:0 18px;box-sizing:border-box">{icon("flash",22,AMB)}<div role="slider" tabindex="0" aria-label="قوة الفلاش" aria-valuenow="40" style="flex:1;height:10px;border-radius:5px;background:#41517C;position:relative"><div style="position:absolute;right:0;top:0;width:40%;height:10px;border-radius:5px;background:{AMB}"></div><div style="position:absolute;right:calc(40% - 13px);top:-8px;width:26px;height:26px;border-radius:13px;background:{CREAM}"></div></div></div>'
live('LiveFlash','الفلاش يعمل','sleep','هادئ',arc=1,on=(1,1,1),extra=bar)
live('LiveNoSound','بلا صوت','wait','بلا صوت',AMB)
live('LiveReconnecting','إعادة الاتصال','wait','إعادة الاتصال',veil=.45,op=.45,bat=False)
live('LiveLost','انقطع الاتصال','lost','انقطع الاتصال',RED,edge=RED,veil=.68,op=.45,bat=False,extra=txt('آخر صورة 21:38',40,360,310,22,CREAM,F,700)+txt('تحقّق من شبكة Wi-Fi',40,396,310,16,CREAM,None,500))
sheet=lambda y:f'<path d="M0 {y+34}Q195 {y-34} 390 {y+34}V844H0Z" fill="{NIGHT}"/>'
rib=''.join(f'<path d="M{34+i*6.9:.0f} 606v-{h}" stroke="{c}" stroke-width="4" stroke-linecap="round"/>' for i,(h,c) in enumerate([( (44,AMB) if i in(18,19) else (30,CREAM) if i in(9,33) else (5+(i*7)%9,"#7F8DB0")) for i in range(48)]))
rows=''
for y,a,b,c,col in((634,'20:56','حركة','',CREAM),(684,'20:39','بكاء','دقيقتان',AMB),(734,'20:21','حركة','',CREAM)):
    rows+=f'<div style="position:absolute;left:28px;top:{y}px;width:334px;height:50px;display:flex;align-items:center;gap:14px;font-size:16px;color:{CREAM};border-bottom:1px solid #33436B"><span style="width:52px;color:#D5DCEC;font-variant-numeric:tabular-nums">{a}</span><span style="width:12px;height:12px;border-radius:6px;background:{col}"></span><span style="font-weight:600">{b}</span><span style="margin-inline-start:auto;font-size:14px;color:#D5DCEC">{c}</span></div>'
rows+=f'<button style="position:absolute;left:28px;top:786px;width:334px;height:48px;display:flex;align-items:center;gap:12px;font-size:16px">{icon("set",22,CREAM)}<span>الإعدادات</span><span style="margin-inline-start:auto">{icon("chev",20,CREAM)}</span></button>'
P('LiveSheet','سجل الليلة',ngt,feed()+svg(sheet(500)+mface('sleep',195,490)+rib)+txt('سجل الليلة',95,520,200,18,CREAM,F)+rows,bg='#000')
def ask(n,title,body):
    P(n,title,ngt,feed()+dim(.55)+svg(sheet(520)+mface('sleep',195,510,32))+txt('إنهاء المراقبة؟',24,562,342,25,CREAM,F,700,'center',1.4)+txt(body,40,604,310,16,'#D5DCEC',None,500,'center',1.6)+pri('متابعة المراقبة',664,ngt)+sec('إنهاء',736,ngt),bg='#000')
ask('LiveEnd','تأكيد الإنهاء','سيتوقف الصوت والصورة على هذا الهاتف')
P('BabyWaiting','هاتف الطفل: بانتظار',ngt,feed()+svg(hill(650)+mface('sleep',195,642,28))+bk(ngt)+txt('جاهز',24,678,342,25,CREAM,F,700,'center',1.3)+txt('بانتظار هاتف الوالدين',24,712,342,16,'#D5DCEC',None,500,'center',1.5)+sec('رمز QR',756,ngt),bg='#000')
P('BabyQr','هاتف الطفل: الرمز',day,svg(moon(195,186,44,'awake')+hills(day,560)+f'<rect x="65" y="216" width="260" height="260" rx="32" fill="#fff"/><g transform="translate(0 0)">{qr(95,246,200)}</g><path d="M150 222a15 13 0 0 1 30 0M210 222a15 13 0 0 1 30 0" fill="#FFD15C"/>')+bk(day)+txt('امسح الرمز بهاتف الوالدين',24,560,342,24,'#12231C',F,700,'center',1.4)+sec('إخفاء الرمز',734,day))
def face(kind):
    m=moon(195,300,86,'sleep' if kind=='cam' else 'awake')
    if kind=='mic': m=m.replace('<path d="M-9 14q9 9 18 0"','<path d="M-8 19q8-7 16 0"')
    if kind=='cam': return m+f'<path d="M111 276Q195 254 279 276" stroke="{INK}" stroke-width="7"/><path d="M128 270q67-16 134 0c10 34-8 58-34 54-18-3-22-18-33-18s-15 15-33 18c-26 4-44-20-34-54Z" fill="#F2715A"/>'+badge(265,370,'cam')
    return m+f'<path d="M112 290C104 176 286 176 278 290" stroke="#F2715A" stroke-width="14" stroke-linecap="round"/><circle cx="112" cy="302" r="32" fill="#D95B45"/><circle cx="278" cy="302" r="32" fill="#D95B45"/><circle cx="112" cy="302" r="18" fill="#F2917A"/><circle cx="278" cy="302" r="18" fill="#F2917A"/>'+badge(195,374,'mic')
def badge(x,y,k):
    i={'mic':'<rect x="-6" y="-15" width="12" height="20" rx="6"/><path d="M-12-1c0 16 24 16 24 0M0 11v6M-15-15 15 17"/>','cam':'<rect x="-16" y="-9" width="21" height="18" rx="4"/><path d="M5-2l10-6V8L5 2M-16-16 14 16"/>'}[k]
    return f'<g transform="translate({x} {y})"><circle r="32" fill="{INK}"/><g stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round">{i}</g></g>'
def blocked(n,title,k,h1,sub,p,s):
    P(n,title,day,svg(face(k)+hills(day,560))+bk(day)+txt(h1,24,430,342,27,INK,F,700,'center',1.4)+txt(sub,40,474,310,16,INK,None,500,'center',1.6)+pri(p,662,day)+sec(s,734,day))
blocked('BabyNoMic','قبل الاتصال: الميكروفون لا يعمل','mic','الميكروفون لا يعمل','سترى طفلك، لكن لن تسمعه.','حاول مرة أخرى','تخطّي')
blocked('CameraBlocked','الكاميرا مغلقة','cam','الكاميرا مغلقة','اسمح لنونو باستخدام الكاميرا','فتح الإعدادات','حاول مرة أخرى')
P('BabyLive','هاتف الطفل: متصل',ngt,feed()+svg(hill(650)+mface('sleep',195,642,28))+f'<div style="position:absolute;left:0;top:682px;width:390px;display:flex;justify-content:center;gap:14px;align-items:center;font-size:15px;color:{CREAM}"><span style="font-family:\'{F}\';font-weight:700;font-size:20px">متصل</span><span>1:24:07</span><span>هاتفان يشاهدان</span></div>'+txt('تنطفئ الشاشة بعد 30 ثانية',24,718,342,14,'#D5DCEC',None,500)+sec('إنهاء',756,ngt),bg='#000')
P('BabyDim','هاتف الطفل: الشاشة المعتمة',ngt,svg(f'<circle cx="195" cy="360" r="40" stroke="#8A7747" stroke-width="3"/><path d="M175 356q7 8 14 0M201 356q7 8 14 0M189 376q6 5 12 0" stroke="#8A7747" stroke-width="3" stroke-linecap="round"/>')+txt('متصل',24,418,342,24,'#A3A8B5',F)+txt('المس الشاشة لإظهار الكاميرا',24,454,342,15,'#8D93A1',None,500),bg='#000')
def seg(o,i,t,w='100%'):
    return f'<div style="display:flex;background:{t.seg};border-radius:22px;padding:0;width:{w};height:44px">'+''.join(f'<button style="flex:1;height:44px;border-radius:22px;font-size:14px;font-weight:600;color:{(t.prit if k==i else t.ink)};background:{t.pri if k==i else "transparent"}">{x}</button>' for k,x in enumerate(o))+'</div>'
def sett(n,title,t,th):
    c=lambda h,x:f'<h2 style="margin:0;font-size:15px;font-weight:600;color:{t.ink};padding:0 8px">{h}</h2><div style="background:{t.card};border-radius:24px;padding:10px 16px;display:flex;flex-direction:column;gap:10px">{x}</div>'
    l=lambda ic,s:f'<span style="display:flex;gap:10px;align-items:center;font-size:16px;font-weight:500">{icon(ic,22,t.ink)}{s}</span>'
    r=lambda a,b:f'<div style="display:flex;justify-content:space-between;align-items:center;min-height:48px">{a}{b}</div>'
    sw=lambda s:f'<button role="switch" aria-checked="true" aria-label="{s}" style="width:56px;height:48px;display:flex;align-items:center"><span style="width:56px;height:32px;border-radius:16px;background:{"#2F7D5B" if t is day else "#74B8A8"};position:relative;display:block"><span style="position:absolute;left:4px;top:4px;width:24px;height:24px;border-radius:12px;background:#FFE9A8"></span></span></button>'
    lv=['منخفضة','متوسطة','عالية']
    o=f'<div style="position:absolute;left:24px;top:120px;width:342px;display:flex;flex-direction:column;gap:8px;color:{t.ink}">'
    o+=c('عام',r(l('globe','اللغة'),seg(['العربية','English'],0,t,'190px'))+r(l('theme','المظهر'),seg(['تلقائي','داكن','فاتح'],th,t,'210px')))
    o+=c('التنبيهات',l('wave','حساسية البكاء')+seg(lv,1,t)+l('move','حساسية الحركة')+seg(lv,0,t))
    o+=c('المراقبة',r(l('night','الوضع الليلي التلقائي'),sw('الوضع الليلي التلقائي'))+r(l('pip','النافذة العائمة عند الخروج'),sw('النافذة العائمة عند الخروج')))
    o+=f'<button style="margin-top:4px;background:{t.card};border-radius:24px;padding:0 16px;height:56px;display:flex;align-items:center;justify-content:space-between">{l("lock","الخصوصية")}{icon("chev",20,t.ink)}</button></div>'
    P(n,title,t,svg(stars(t)+moon(48,82,22)+(hills(t,790)))+bk(t)+txt('الإعدادات',100,62,206,26,t.ink,F,700,'right',1.5)+o)
sett('Settings','الإعدادات',day,2); sett('SettingsNight','الإعدادات، مظهر داكن',ngt,1)
pr=''
for ic,a,b in(('phone','بث مباشر بين الهاتفين','عبر Wi-Fi منزلك، مشفّر، ولا يخرج إلى الإنترنت.'),('user','لا حساب ولا تسجيل','بلا إعلانات ولا تتبّع.'),('trash','لا خادم ولا تخزين','يجد الهاتفان بعضهما على شبكتك، ولا يُسجَّل أي شيء.'),('eye','من يستطيع المشاهدة','أي هاتف على شبكة Wi-Fi نفسها يتصل دون إذن. استخدم شبكة تثق بها.')):
    pr+=f'<div style="display:flex;gap:12px"><span style="flex:none;padding-top:2px">{icon(ic,22,INK)}</span><div><h2 style="margin:0;font-size:16px;font-weight:600;line-height:1.5">{a}</h2><p style="margin:0;font-size:14px;line-height:1.55;color:#3A4A6B">{b}</p></div></div>'
P('Privacy','الخصوصية',day,svg(hills(day,380)+f'<g transform="translate(108 28) scale(.475)">{house(day,True,"ok")}</g>')+f'<div style="position:absolute;left:0;top:414px;width:390px;height:430px;background:{day.g2}"></div>'+bk(day)+txt('الخصوصية',160,62,146,26,INK,F,700,'right',1.5)+txt('الصورة والصوت لا يغادران بيتك',24,414,342,22,'#12231C',F,700,'center',1.5)+f'<div style="position:absolute;left:24px;top:460px;width:310px;background:#fff;border-radius:28px;padding:18px 16px;display:flex;flex-direction:column;gap:13px">{pr}</div>')
pip=lambda x,k,c,a:f'<div style="position:absolute;left:{x}px;top:470px;width:158px;height:281px;border-radius:22px;overflow:hidden;box-sizing:border-box;border:{5 if k!="sleep" else 3}px solid {c}"><img src="{FEED}" alt="" style="position:absolute;inset:0;width:100%;height:100%;object-fit:cover"><svg aria-hidden="true" style="position:absolute;left:0;bottom:4px" width="152" height="64" viewBox="0 0 152 64" fill="none">{snd(a,AMB,76,42)}{mface(k,76,42,17)}</svg></div>'
P('LivePip','النافذة العائمة: هادئ وبكاء',day,pip(24,'sleep','#E3B04B',0)+pip(208,'cry',AMB,2)+txt('فوق أي تطبيق آخر',24,400,342,22,INK,F),bg='#EDF0F4')
import json
json.dump(names,open('names.json','w'))
