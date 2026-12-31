import sys,json,math
FEED=sys.argv[1]; OUT=sys.argv[2]
INK='#24324F'
def page(name,title,font,body,css=''):
    fam=font.replace(' ','+')
    h=f'''<!doctype html>
<html lang="ar">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family={fam}:wght@500;700&amp;family=Readex+Pro:wght@400;500;600&amp;display=block">
<style>
body{{margin:0;text-wrap:balance}}
button{{font:inherit;color:inherit;border:0;padding:0;margin:0;background:none;cursor:pointer}}
{css}
@media (prefers-reduced-motion:reduce){{*{{animation:none!important}}}}
</style>
</helmet>
{body}
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{{"$preview":{{"width":390,"height":844}}}}'>
class Component extends DCLogic {{
renderVals() {{ return {{}}; }}
}}
</script>
</body>
</html>'''
    open(f'{OUT}/{name}.dc.html','w').write(h)
def root(bg,inner,ink=INK):
    return f'<div dir="rtl" style="width:390px;height:844px;position:relative;overflow:hidden;box-sizing:border-box;background:{bg};color:{ink};font-family:\'Readex Pro\',sans-serif">{inner}</div>'
def svg(inner,x=0,y=0,w=390,h=844,vb=None):
    return f'<svg aria-hidden="true" style="position:absolute;left:{x}px;top:{y}px;pointer-events:none" width="{w}" height="{h}" viewBox="{vb or f"0 0 {w} {h}"}" fill="none">{inner}</svg>'
def txt(s,x,y,w,size,color,font=None,weight=700,align='center',lh=1.3):
    f=f"font-family:'{font}','Readex Pro',sans-serif;" if font else ''
    return f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;font-size:{size}px;line-height:{lh};font-weight:{weight};color:{color};text-align:{align};{f}">{s}</div>'
def feed(): return f'<img src="{FEED}" alt="صورة مباشرة للطفل نائمًا" style="position:absolute;inset:0;width:390px;height:844px;object-fit:cover">'
def baby(x,y,s,skin='#F6C9A6',wrap='#FFFFFF',dot='#F2715A',hair='#7A4B32'):
    return f'''<g transform="translate({x} {y}) scale({s})"><path d="M-30 6C-34 40-22 66 0 66S34 40 30 6Z" fill="{wrap}"/><path d="M-29 24C-10 34 14 32 30 16" stroke="{dot}" stroke-width="4" stroke-linecap="round"/><circle cx="-10" cy="46" r="3" fill="{dot}"/><circle cx="8" cy="50" r="3" fill="{dot}"/><circle cx="2" cy="38" r="3" fill="{dot}"/><circle cy="-8" r="25" fill="{skin}"/><path d="M-6-32c4-8 12-6 10 0" stroke="{hair}" stroke-width="4" stroke-linecap="round"/><path d="M-14-8q5 5 9 0M5-8q5 5 9 0" stroke="{INK}" stroke-width="2.6" stroke-linecap="round"/><path d="M-4 3q4 4 8 0" stroke="{INK}" stroke-width="2.4" stroke-linecap="round"/><circle cx="-16" cy="0" r="4" fill="#F2917A" opacity=".55"/><circle cx="16" cy="0" r="4" fill="#F2917A" opacity=".55"/></g>'''
def crib(x,y,w,h,c,mat='#FFFFFF'):
    n=7; bars=''.join(f'<path d="M{x+14+i*(w-28)/(n-1):.0f} {y+16}V{y+h-12}" stroke="{c}" stroke-width="5" stroke-linecap="round"/>' for i in range(n))
    return f'<rect x="{x+8}" y="{y+h-26}" width="{w-16}" height="16" rx="6" fill="{mat}"/>{bars}<path d="M{x+6} {y+14}H{x+w-6}M{x+6} {y+h-10}H{x+w-6}" stroke="{c}" stroke-width="9" stroke-linecap="round"/><path d="M{x+6} {y-10}V{y+h+8}M{x+w-6} {y-10}V{y+h+8}" stroke="{c}" stroke-width="10" stroke-linecap="round"/>'
def parent(x,y,s,shirt='#2F7F93',chair='#F2715A',skin='#E9B48E',hair='#3A2A2A'):
    return f'''<g transform="translate({x} {y}) scale({s})"><path d="M-58-6c0-34 18-54 58-54s58 20 58 54v66h-116Z" fill="{chair}"/><rect x="-72" y="6" width="28" height="58" rx="14" fill="{chair}"/><rect x="44" y="6" width="28" height="58" rx="14" fill="{chair}"/><path d="M-34 64c-2-38 6-54 34-54s36 16 34 54Z" fill="{shirt}"/><circle cy="-14" r="24" fill="{skin}"/><path d="M-25-12c-4-24 10-34 26-34 18 0 28 14 24 34-6-4-10-10-12-16-10 6-24 8-32 6-2 4-3 8-6 10Z" fill="{hair}"/><path d="M-11-8v2M9-8v2" stroke="{INK}" stroke-width="4" stroke-linecap="round"/><path d="M-6 0q5 5 10 0" stroke="{INK}" stroke-width="2.6" stroke-linecap="round"/><rect x="-13" y="26" width="26" height="36" rx="6" fill="{INK}"/><rect x="-9" y="30" width="18" height="28" rx="3" fill="#FFF3C9"/><circle cx="-14" cy="46" r="6" fill="{skin}"/><circle cx="14" cy="46" r="6" fill="{skin}"/></g>'''
def moon(cx,cy,r,face='sleep',c='#FFD15C',sh='#F5B93A'):
    s=r/60
    eyes={'sleep':'<path d="M-24-4q8 9 16 0M8-4q8 9 16 0" stroke="#24324F" stroke-width="4" stroke-linecap="round"/><path d="M-6 16q6 6 12 0" stroke="#24324F" stroke-width="4" stroke-linecap="round"/>','awake':'<circle cx="-16" cy="-4" r="4.5" fill="#24324F"/><circle cx="16" cy="-4" r="4.5" fill="#24324F"/><path d="M-9 14q9 9 18 0" stroke="#24324F" stroke-width="4" stroke-linecap="round"/>'}[face]
    return f'<g transform="translate({cx} {cy}) scale({s:.3f})"><circle r="60" fill="{c}"/><path d="M36-48A60 60 0 1 1-48 36 66 66 0 0 0 36-48Z" fill="{sh}" opacity=".45"/><circle cx="-34" cy="12" r="8" fill="#F2917A" opacity=".6"/><circle cx="34" cy="12" r="8" fill="#F2917A" opacity=".6"/>{eyes}</g>'
IC={'sound':'<path d="M4 10v4h3.5L12 18V6L7.5 10Z"/><path d="M15.5 9.5q2 2.5 0 5M18 7.5q3.6 4.5 0 9"/>','flash':'<path d="M13 3 6 13.5h5L10 21l8-11h-5.4Z"/>','night':'<path d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10Z"/>','x':'<path d="M6 6l12 12M18 6 6 18"/>','set':'<path d="M4 8h8M17 8h3M4 16h3M12 16h8"/><circle cx="14.5" cy="8" r="2.4"/><circle cx="9.5" cy="16" r="2.4"/>','bat':'<rect x="3" y="7.5" width="15" height="9" rx="3"/><path d="M21 11v2"/>'}
def icon(k,size,c,sw=2.2): return f'<svg aria-hidden="true" width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{c}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round">{IC[k]}</svg>'
def btn(label,x,y,w,h,style,inner=''):
    return f'<button aria-label="{label}" style="position:absolute;left:{x}px;top:{y}px;width:{w}px;height:{h}px;display:flex;align-items:center;justify-content:center;{style}">{inner}</button>'
def topbar(ink,fill,font):
    return txt('نونو',246,60,120,34,ink,font,700,'right',1.2)+btn('الإعدادات',24,60,48,48,f'border-radius:24px;background:{fill};',icon('set',24,ink))+f'<button style="position:absolute;left:82px;top:60px;height:48px;padding:0 20px;border-radius:24px;background:{fill};color:{ink};font-size:16px;font-weight:500">English</button>'
def status(ink,y,word,font):
    return f'<div style="position:absolute;left:0;width:390px;top:{y}px;display:flex;gap:16px;justify-content:center;align-items:center;font-size:16px;color:{ink};font-variant-numeric:tabular-nums"><span style="font-weight:700;font-size:18px;font-family:\'{font}\',\'Readex Pro\',sans-serif">{word}</span><span>1:24:07</span><span style="display:flex;gap:5px;align-items:center" dir="ltr">78%{icon("bat",20,ink,2)}</span></div>'
def arcs(cx,cy,rs,c,w=5,a0=-38,a1=38,side=1):
    o=''
    for i,r in enumerate(rs):
        p=[(cx+side*r*math.cos(math.radians(a)),cy+r*math.sin(math.radians(a))) for a in (a0,a1)]
        o+=f'<path d="M{p[0][0]:.1f} {p[0][1]:.1f}A{r} {r} 0 0 {1 if side>0 else 0} {p[1][0]:.1f} {p[1][1]:.1f}" stroke="{c}" stroke-width="{w}" stroke-linecap="round" opacity="{1-.25*i}"/>'
    return o

# C: the house and its moon
F='Baloo Bhaijaan 2'
star=lambda x,y,r,c:f'<path d="M{x} {y-r}Q{x} {y} {x+r} {y}Q{x} {y} {x} {y+r}Q{x} {y} {x-r} {y}Q{x} {y} {x} {y-r}Z" fill="{c}"/>'
sky='#BFE4F3'
house=f'''<path d="M-10 742Q90 700 200 726T400 712V850H-10Z" fill="#7CC29A"/><path d="M-10 790Q120 760 400 784V850H-10Z" fill="#5FAE83"/>
<path d="M84 300V222h34v52Z" fill="#D95B45"/><path d="M22 352 195 216 368 352Z" fill="#F2715A" stroke="#F2715A" stroke-width="22" stroke-linejoin="round"/>
<rect x="34" y="346" width="322" height="420" rx="14" fill="#FFF6E3"/>
<rect x="48" y="360" width="294" height="190" rx="18" fill="#FFD97A"/><rect x="48" y="564" width="294" height="190" rx="18" fill="#9ADBCB"/>
<path d="M48 508H342V532a18 18 0 0 1-18 18H66a18 18 0 0 1-18-18Z" fill="#F0B94A"/><path d="M48 712H342V736a18 18 0 0 1-18 18H66a18 18 0 0 1-18-18Z" fill="#6DBFAC"/>
<rect x="272" y="378" width="50" height="50" rx="25" fill="{sky}"/><path d="M297 378V428M272 403H322" stroke="#FFF6E3" stroke-width="5"/>'''
house+=baby(116,462,.82)+crib(58,452,118,74,'#FFFFFF','#FFF6E3')
house+=f'<path d="M116 366V384" stroke="{INK}" stroke-width="2.5"/><path d="M84 388Q116 376 148 388" stroke="{INK}" stroke-width="2.5" stroke-linecap="round"/><path d="M84 388v10M116 384v18M148 388v8" stroke="{INK}" stroke-width="2"/>'+star(84,406,9,'#F2715A')+'<circle cx="116" cy="410" r="7" fill="#4E9FC4"/>'+star(148,404,9,'#FFFFFF')
house+=parent(118,672,.88)+'<path d="M308 712V664" stroke="#24324F" stroke-width="5" stroke-linecap="round"/><path d="M286 668l9-28h26l9 28Z" fill="#FFF3C9"/>'
role=svg(f'<ellipse cx="44" cy="250" rx="34" ry="12" fill="#fff"/><circle cx="50" cy="240" r="15" fill="#fff"/>'+moon(326,232,38)+house)
role+=topbar(INK,'#FFFFFF',F)
role+=txt('أين سيكون هذا الهاتف؟',24,128,342,27,INK,F,700,'right',1.35)
role+=btn('هاتف الطفل. ضعه بجانب السرير',48,360,294,190,'border-radius:18px;')+btn('هاتف الوالدين. شاهد واسمع طفلك',48,564,294,190,'border-radius:18px;')
role+=txt('هاتف الطفل',170,436,152,24,INK,F,700,'right')+txt('ضعه بجانب السرير',170,468,152,15,INK,None,500,'right')
role+=txt('هاتف الوالدين',186,642,140,24,INK,F,700,'right').replace('left:186px;top:642px','left:180px;top:574px')+txt('شاهد واسمع طفلك',180,606,146,15,INK,None,500,'right')
page('HouseRole','البيت والقمر: اختيار الهاتف',F,root(sky,role))
night='#26375C'
def controls(y,fills,inks,rad='34px',extra=''):
    o=''
    for (k,l),x,f,i in zip([('night','الوضع الليلي'),('flash','الفلاش'),('sound','الصوت')],(63,161,259),fills,inks):
        o+=btn(l,x,y,68,68,f'border-radius:{rad};background:{f};{extra}',icon(k,30,i))
    return o
live=feed()+svg(f'<path d="M0 676Q195 604 390 676V844H0Z" fill="{night}"/>'+arcs(195,646,(56,),'#FFD15C',5,-62,-30)+arcs(195,646,(56,),'#FFD15C',5,-62,-30,-1)+moon(195,646,40))
live+=btn('إغلاق',24,60,48,48,f'border-radius:24px;background:{night};',icon('x',24,'#FFF6E3'))
live+=controls(706,['#FFD15C','#3B5080','#FFD15C'],[INK,'#FFF6E3',INK])
live+=status('#FFF6E3',792,'هادئ',F)
page('HouseLive','البيت والقمر: المشاهدة',F,root('#000',live))

# A: the cot mobile
F='Marhey'
wall='#FFE9B8'
def felt(d,c): return f'<path d="{d}" fill="{c}"/><path d="{d}" stroke="#fff" stroke-width="2.5" stroke-dasharray="7 7" stroke-linecap="round" opacity=".75" transform="translate(0 0)"/>'
def circ(cx,cy,r,c): return f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{c}"/><circle cx="{cx}" cy="{cy}" r="{r-9}" stroke="#fff" stroke-width="2.5" stroke-dasharray="8 8" stroke-linecap="round" opacity=".85"/>'
m=f'<path d="M40 212Q195 176 350 212" stroke="#B9774A" stroke-width="12" stroke-linecap="round"/><path d="M118 198V262M274 198V492" stroke="{INK}" stroke-width="2.5"/>'
m+=circ(130,392,122,'#7FC4DE')+circ(262,624,130,'#F58F75')
m+=baby(130,366,.98)+crib(64,356,132,82,'#FFFFFF','#FFF6E3')+parent(262,598,1.0,chair='#FFD15C')
m=m.replace('M118 198V262','M130 197V270').replace('M274 198V492','M284 200V496')
m+='<path d="M338 210V262" stroke="#24324F" stroke-width="2.5"/>'+star(338,284,26,'#F58F75')
role=svg(m)+topbar(INK,'#FFFFFF',F)+txt('كيف ستستخدم هذا الهاتف؟',20,122,350,25,INK,F,700,'right',1.4)
role+=btn('هاتف الطفل',8,270,244,244,'border-radius:122px;')+btn('هاتف الوالدين',132,494,260,260,'border-radius:130px;')
role+=txt('هاتف الطفل',30,454,200,22,INK,F)+txt('هاتف الوالدين',162,686,200,22,INK,F)
role+=txt('علّقه قرب السرير، والآخر معك',40,780,310,16,INK,None,500)
page('MobileRole','لعبة السرير: اختيار الهاتف',F,root(wall,role))
b=''
for x,l,k in ((60,34,'s'),(128,58,'c'),(195,40,'m'),(262,62,'d'),(330,36,'s2')):
    b+=f'<g transform="rotate({(x%7-3)*1.6:.1f} {x} 0)"><path d="M{x} 0V{l}" stroke="#FFF6E3" stroke-width="2.5"/>'
    b+={'s':star(x,l+20,22,'#FFD15C'),'c':f'<ellipse cx="{x}" cy="{l+16}" rx="27" ry="14" fill="#fff"/><circle cx="{x-5}" cy="{l+8}" r="14" fill="#fff"/>','m':moon(x,l+22,23),'d':f'<circle cx="{x}" cy="{l+17}" r="18" fill="#7FC4DE"/>','s2':star(x,l+20,22,'#F58F75')}[k]+'</g>'
live=feed()+svg(b)
live+=svg('<path d="M0 690q24-26 49 0t49 0 49 0 49 0 49 0 49 0 49 0 49 0V844H0Z" fill="#70452F"/>')
live+=btn('إغلاق',24,120,48,48,'border-radius:24px;background:#70452F;',icon('x',24,'#FFF1D6'))
st='box-shadow:inset 0 0 0 5px rgba(0,0,0,0),inset 0 0 0 7px rgba(255,255,255,.6);'
live+=controls(712,['#F9C23C','#8C5B41','#7FC4DE'],[INK,'#FFF1D6',INK],'34px',st)+status('#FFF1D6',795,'هادئ',F)
page('MobileLive','لعبة السرير: المشاهدة',F,root('#000',live))

# B: the quilt
F='Rubik'
cols=['#F8B8A5','#A9D6E5','#FFE08A','#B9DDB0','#FFFFFF','#F2917A','#7DBBD3']
def patch(x,y,w,h,c,p=0):
    o=f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="{c}"/><rect x="{x+7}" y="{y+7}" width="{w-14}" height="{h-14}" rx="9" stroke="#fff" stroke-width="2.4" stroke-dasharray="7 6" stroke-linecap="round" opacity=".9"/>'
    cx,cy=x+w/2,y+h/2
    if p==1:o+=star(cx,cy,20,'#fff')
    if p==2:o+=f'<circle cx="{cx-12}" cy="{cy-10}" r="6" fill="#fff"/><circle cx="{cx+12}" cy="{cy-2}" r="6" fill="#fff"/><circle cx="{cx-4}" cy="{cy+16}" r="6" fill="#fff"/>'
    if p==3:o+=f'<path d="M{cx} {cy+16}C{cx-34} {cy-4} {cx-14} {cy-26} {cx} {cy-8}C{cx+14} {cy-26} {cx+34} {cy-4} {cx} {cy+16}Z" fill="#fff"/>'
    return o
q=''
for j,y in enumerate((0,)): pass
q+=patch(6,206,280,250,'#FFE08A')+patch(292,206,92,122,'#F8B8A5',3)+patch(292,334,92,122,'#A9D6E5',1)
q+=patch(6,462,92,122,'#B9DDB0',2)+patch(6,590,92,122,'#F8B8A5',1)+patch(104,462,280,250,'#A9D6E5')
for i,(c,p) in enumerate((('#FFE08A',1),('#F2917A',2),('#B9DDB0',3),('#F8B8A5',0))): q+=patch(6+i*95.3,718,89,120,c,p)
q+=baby(146,316,1.05)+crib(74,310,144,84,'#FFFFFF','#FFF6E3')+parent(244,568,1.02)
role=svg(q)+topbar(INK,'#FFFFFF',F)+txt('كيف ستستخدم هذا الهاتف؟',20,130,350,25,INK,F,700,'right',1.4)
role+=btn('هاتف الطفل',6,206,280,250,'border-radius:14px;')+btn('هاتف الوالدين',104,462,280,250,'border-radius:14px;')
role+=txt('هاتف الطفل',26,412,240,22,INK,F)+txt('هاتف الوالدين',124,666,240,22,INK,F)
page('QuiltRole','اللحاف: اختيار الهاتف',F,root('#FDF1E4',role))
pts='M0 660Q50 640 98 656T195 650T292 658T390 648V844H0Z'
q=f'<path d="{pts}" fill="#7A3E52"/><path d="M0 674Q50 654 98 670T195 664T292 672T390 662" stroke="#fff" stroke-width="3" stroke-dasharray="8 7" stroke-linecap="round"/>'
live=feed()+svg(q)
for (k,l),x,c in zip([('night','الوضع الليلي'),('flash','الفلاش'),('sound','الصوت')],(28,146,264),('#FFE08A','#93566A','#A9D6E5')):
    live+=btn(l,x,696,98,84,f'border-radius:16px;background:{c};outline:2.4px dashed {"#D9A9B6" if c=="#93566A" else "#fff"};outline-offset:-9px;',icon(k,32,'#FFF1E6' if k=='flash' else INK))
live+=btn('إغلاق',24,60,48,48,'border-radius:16px;background:#7A3E52;',icon('x',24,'#FFF1E6'))+status('#FFF1E6',796,'هادئ',F)
page('QuiltLive','اللحاف: المشاهدة',F,root('#000',live))
