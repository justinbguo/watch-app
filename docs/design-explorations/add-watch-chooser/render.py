"""Render proposal artwork only. Does not alter the shipping app."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math, json, random

OUT = Path(__file__).resolve().parent
ROOT = OUT.parents[2]
FONTS = ROOT / 'apps/ios/WatchApp/Resources/Fonts'
ASSETS = ROOT / 'apps/ios/WatchApp/Resources/Assets.xcassets'
S = 3
W, H = 402, 874
PAPER, INK, MUTED, GREEN = '#F5F2EB', '#18261E', '#61685E', '#006039'
STONE, LINE, WHITE = '#E8E6DF', '#D7DACF', '#FFFEFB'

def font(size, weight='Regular'):
    name = {'serif':'InstrumentSerif-Regular', 'mono':'JetBrainsMono-Medium'}.get(weight, 'Inter-'+weight)
    return ImageFont.truetype(str(FONTS / (name+'.ttf')), round(size*S))

class Canvas:
    def __init__(self, w=W, h=H, color=PAPER):
        self.im = Image.new('RGBA', (round(w*S), round(h*S)), color)
        self.d = ImageDraw.Draw(self.im)
    def rect(self, box, fill, radius=0, outline=None, width=1):
        b=tuple(round(v*S) for v in box)
        self.d.rounded_rectangle(b, round(radius*S), fill=fill, outline=outline, width=round(width*S))
    def line(self, points, fill=INK, width=1.5):
        self.d.line([(round(x*S),round(y*S)) for x,y in points],fill=fill,width=round(width*S),joint='curve')
    def ellipse(self, box, fill=None, outline=None, width=1.5):
        self.d.ellipse(tuple(round(v*S) for v in box), fill, outline, round(width*S))
    def text(self, xy, t, size=16, weight='Regular', color=INK, anchor=None):
        self.d.text((round(xy[0]*S),round(xy[1]*S)),t,font=font(size,weight),fill=color,anchor=anchor,spacing=round(5*S))
    def center(self,y,t,size=16,weight='Regular',color=INK):
        self.text((W/2,y),t,size,weight,color,'mt')
    def icon(self,name,x,y,size=22,color=INK):
        k=size/24
        def l(pts,w=1.7): self.line([(x+a*k,y+b*k) for a,b in pts],color,w*k)
        def r(b,rad=2): self.rect([x+b[0]*k,y+b[1]*k,x+b[2]*k,y+b[3]*k],None,rad*k,color,1.7*k)
        def e(b,fill=None): self.ellipse([x+b[0]*k,y+b[1]*k,x+b[2]*k,y+b[3]*k],fill,color,1.7*k)
        if name=='close': l([(6,6),(18,18)]); l([(18,6),(6,18)])
        elif name=='arrow': l([(8,5),(15,12),(8,19)])
        elif name=='camera':
            l([(2,8),(7,8),(9,4),(15,4),(17,8),(22,8),(22,20),(2,20),(2,8)])
            e([8,9,16,17])
        elif name=='photo':
            r([2,3,22,21],3); e([14,6,17,9]); l([(3,17),(8,11),(14,17),(18,13),(22,17)])
        elif name=='search': e([2,2,17,17]); l([(15,15),(22,22)],2)
        elif name=='link':
            l([(9,7),(12,4),(17,3),(21,7),(20,12),(17,15)])
            l([(15,17),(12,20),(7,21),(3,17),(4,12),(7,9)])
            l([(8,16),(16,8)])
        elif name=='plus': l([(12,4),(12,20)]); l([(4,12),(20,12)])
        elif name=='edit':
            l([(4,16),(16,4),(20,8),(8,20),(3,21),(4,16)])
            l([(13,7),(17,11)])
        elif name=='flash': l([(14,1),(4,14),(11,14),(10,23),(20,9),(13,9),(14,1)])
        elif name=='check': l([(4,12),(10,18),(21,6)],2)
        elif name=='right': l([(3,12),(21,12)]); l([(15,6),(21,12),(15,18)])
    def status(self, dark=False):
        c=WHITE if dark else INK
        self.text((28,20),'9:41',15,'SemiBold',c)
        self.rect((145,12,257,43),'#080B09',18)
        for i in range(4): self.rect((313+i*4,31-i*2,315+i*4,36),c,0.7)
        self.d.arc((round(336*S),round(24*S),round(353*S),round(40*S)),205,335,fill=c,width=round(1.8*S))
        self.d.arc((round(340*S),round(28*S),round(349*S),round(38*S)),205,335,fill=c,width=round(1.8*S))
        self.ellipse((343,34,345,36),c)
        self.rect((359,25,379,35),None,3,c,1)
        self.rect((361,27,376,33),c,1)
        self.rect((380,28,382,32),c,1)
    def home(self,dark=False): self.rect((133,857,269,862),WHITE if dark else INK,3)
    def button(self,y,label,icon=None,primary=True,x=24,width=354):
        bg=GREEN if primary else STONE
        ink=WHITE if primary else INK
        self.rect((x,y,x+width,y+54),bg,16)
        tw=self.d.textlength(label,font=font(16,'SemiBold'))/S
        total=tw+(30 if icon else 0)
        start=x+(width-total)/2
        if icon:self.icon(icon,start,y+16,22,ink)
        self.text((start+(30 if icon else 0),y+17),label,16,'SemiBold',ink)
    def asset(self,slug,box,angle=0,shadow=False):
        p=ASSETS/(slug+'.imageset')/(slug+'.png')
        a=Image.open(p).convert('RGBA'); a=a.crop(a.getbbox())
        a.thumbnail((round((box[2]-box[0])*S),round((box[3]-box[1])*S)),Image.Resampling.LANCZOS)
        if angle:a=a.rotate(angle,resample=Image.Resampling.BICUBIC,expand=True)
        x=round((box[0]+box[2])*S/2-a.width/2);y=round((box[1]+box[3])*S/2-a.height/2)
        if shadow:
            sh=Image.new('RGBA',self.im.size); mask=Image.new('RGBA',a.size,'#10251E'); mask.putalpha(a.getchannel('A').point(lambda p:round(p*.19)))
            sh.alpha_composite(mask,(x+7*S,y+10*S));self.im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(10*S)))
        self.im.alpha_composite(a,(x,y))
    def save(self,name): self.im.convert('RGB').save(OUT/(name+'.png'))

def context():
    c=Canvas()
    c.status();c.text((24,96),'$20,900',49,'serif');c.text((25,157),'+$357.40 (1.7%)',12,'mono',GREEN)
    c.text((160,159),'Past year',11,color=MUTED)
    pts=[(0,294),(42,316),(82,265),(111,282),(149,226),(190,241),(222,204),(257,227),(294,195),(329,211),(368,147),(402,173)]
    c.line(pts,GREEN,2)
    for x,t in zip([40,112,181,252,329],['1M','3M','6M','1Y','All']):c.text((x,354),t,12,color=MUTED)
    c.line([(245,380),(284,380)],INK,1.5)
    shade=Image.new('RGBA',c.im.size,(16,26,21,90));c.im.alpha_composite(shade)
    c.d=ImageDraw.Draw(c.im)
    return c

def quick():
    c=context()
    c.rect((0,409,W,910),PAPER,30)
    c.rect((180,420,222,424),'#C4C8BC',2)
    c.text((24,449),'Add a watch',27,'SemiBold');c.icon('close',354,451,24)
    c.text((24,487),'Choose how to start.',15,color=MUTED)
    c.rect((24,525,378,614),GREEN,18)
    c.icon('camera',43,554,27,WHITE)
    c.text((85,545),'Scan your watch',18,'SemiBold',WHITE)
    c.text((85,574),'Guided front + caseback photos',12,color='#D5E8DC')
    c.icon('arrow',344,559,18,WHITE)
    for y,label,icon,sub in [(636,'Photo library','photo','Use photos you already have'),(704,'Search catalog','search','Find a brand, model or reference'),(772,'Paste a link','link','Start from a listing or image')]:
        c.icon(icon,29,y+6,22)
        c.text((69,y),label,16,'Medium')
        c.text((69,y+24),sub,12,color=MUTED)
        c.icon('arrow',354,y+12,16,MUTED)
        if y<772:c.line([(69,y+55),(378,y+55)],LINE,.7)
    c.home();c.save('01-quick-add');return c

def diagram(back=False):
    c=Canvas(167,225,WHITE)
    c.text((14,13),'02' if back else '01',11,'mono',MUTED)
    # Brand-neutral engraved watch diagrams replace the marketing render.
    outline='#6E8273';fine='#A0AEA1';cx=83.5;cy=101
    c.rect((62,42,105,164),None,8,outline,1.4)
    for y in [46,52,58,143,149,155]:c.line([(64,y),(103,y)],fine,.7)
    c.ellipse((44,61,123,140),WHITE,outline,1.6)
    c.ellipse((49,66,118,135),None,fine,.8)
    c.rect((123,95,128,106),None,1,outline,1)
    if back:
        c.ellipse((57,74,110,127),None,outline,1)
        for a in [45,135,225,315]:
            x=cx+31*math.cos(math.radians(a));y=cy+31*math.sin(math.radians(a));c.line([(x-2,y-1),(x+2,y+1)],outline,1.2)
        c.text((cx,94),'Ref. 01234',7,'mono',outline,'mt')
        c.text((cx,108),'Caseback',6,'Regular',outline,'mt')
    else:
        for i in range(60):
            a=math.radians(i*6-90);r=29 if i%5 else 26
            c.line([(cx+r*math.cos(a),cy+r*math.sin(a)),(cx+31*math.cos(a),cy+31*math.sin(a))],outline,.8 if i%5 else 1.5)
        c.line([(cx-18,cy-12),(cx,cy),(cx+23,cy-20)],INK,2)
        c.line([(cx,cy),(cx-8,cy+20)],GREEN,.8)
        c.ellipse((cx-2,cy-2,cx+2,cy+2),GREEN)
    c.text((14,184),'Caseback' if back else 'Front',16,'Medium')
    c.text((14,207),'Find the reference' if back else 'Identify the model',10,color=MUTED)
    # Soft continuous card mask.
    mask=Image.new('L',c.im.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,c.im.width-1,c.im.height-1),18*S,fill=255)
    c.im.putalpha(mask)
    return c.im

def paste_card(c,a,x,y,angle):
    a=a.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    layer=Image.new('RGBA',c.im.size)
    shadow=Image.new('RGBA',a.size,'#16261D');shadow.putalpha(a.getchannel('A').point(lambda p:round(p*.13)))
    layer.alpha_composite(shadow,(round(x*S),round((y+9)*S)))
    c.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(12*S)))
    c.im.alpha_composite(a,(round(x*S),round(y*S)))

def desk():
    c=Canvas();c.status();c.icon('close',354,78,24)
    c.text((24,123),'Add your watch.',31,'SemiBold')
    c.text((24,170),'A photo of the front. One of the back.',15,color=MUTED)
    paste_card(c,diagram(True),191,266,-8)
    paste_card(c,diagram(False),24,221,8)
    c.center(538,'We’ll help identify the model.',17,'Medium')
    c.center(566,'Review the details before you save.',13,color=MUTED)
    c.button(615,'Photograph your watch','camera')
    c.button(681,'Choose from photos','photo',False)
    c.icon('search',35,777,19);c.text((64,779),'Search catalog',14,'Medium')
    c.line([(208,772),(208,800)],LINE,1)
    c.icon('link',237,777,19);c.text((267,779),'Paste a link',14,'Medium')
    c.home();c.save('02-collectors-desk');return c

def camera():
    c=Canvas(color='#17211C')
    # Illustrative viewfinder content, not an actual camera capture.
    rng=random.Random(28)
    grain=Image.new('RGB',(W,H)); pixels=grain.load()
    for y in range(H):
        for x in range(W):
            n=rng.randint(-4,4); light=max(0,1-math.hypot((x-120)/500,(y-330)/760))
            pixels[x,y]=(int(48+35*light+n),int(52+34*light+n),int(43+30*light+n))
    c.im=grain.resize((W*S,H*S),Image.Resampling.BICUBIC).convert('RGBA');c.d=ImageDraw.Draw(c.im)
    c.asset('watch-cartier-santos-medium',(104,127,307,635),angle=-12,shadow=True)
    # Dark controls use opaque quiet areas, without glass surfaces.
    fade=Image.new('RGBA',c.im.size)
    fd=ImageDraw.Draw(fade)
    for y in range(H*S):
        a=round(230*max(0,(y/S-490)/250)) if y/S>490 else round(165*max(0,1-y/S/180))
        fd.line([(0,y),(W*S,y)],fill=(12,20,16,min(a,245)))
    c.im.alpha_composite(fade);c.d=ImageDraw.Draw(c.im)
    c.status(True);c.icon('close',22,83,24,WHITE);c.icon('flash',354,82,24,WHITE)
    c.center(85,'Front of watch',16,'Medium',WHITE)
    c.center(113,'1 of 2',12,'mono','#D5DED3')
    corners=[[(83,302),(83,277),(108,277)],[(294,277),(319,277),(319,302)],[(83,457),(83,482),(108,482)],[(294,482),(319,482),(319,457)]]
    for p in corners:c.line(p,WHITE,2)
    c.center(570,'Center the dial',23,'SemiBold',WHITE)
    c.center(608,'Next, we’ll photograph the caseback.',13,color='#D4D9D1')
    c.ellipse((165,659,237,731),None,WHITE,2.5);c.ellipse((172,666,230,724),WHITE)
    for x,icon,label in [(51,'link','Link'),(151,'photo','Photos'),(251,'search','Search'),(351,'edit','Add by hand')]:
        c.icon(icon,x-12.5,767,25,WHITE)
        c.text((x,807),label,11.5,'Medium',WHITE,'mt')
    c.home(True);c.save('03-camera-first')
    c.im.resize((603,1311),Image.Resampling.LANCZOS).convert('RGB').save(OUT/'03-camera-first-preview.jpg',quality=94)
    return c

def catalog():
    c=Canvas();c.status();c.text((24,99),'Add a watch',29,'SemiBold');c.icon('close',354,102,24)
    c.rect((24,157,378,215),WHITE,16)
    c.icon('search',41,175,22,MUTED);c.text((77,177),'Brand, model or reference',15,color=MUTED)
    c.text((24,250),'Or start with a photo',14,'Medium',MUTED)
    for x,icon,title in [(24,'camera','Camera'),(146,'photo','Photos'),(268,'link','Link')]:
        c.rect((x,280,x+110,365),GREEN if x==24 else STONE,16)
        color=WHITE if x==24 else INK
        c.icon(icon,x+43,294,24,color);c.text((x+55,334),title,13,'Medium',color,'mt')
    c.text((24,410),'Browse by brand',20,'SemiBold')
    c.icon('right',352,413,21,MUTED)
    for y,brand,sub,slug in [(458,'Rolex','Submariner, Datejust & more','watch-rolex-submariner-124060'),(567,'Omega','Speedmaster, Seamaster & more','watch-omega-speedmaster-professional'),(676,'Cartier','Santos, Tank & more','watch-cartier-santos-medium')]:
        c.text((24,y+22),brand,22,'Medium')
        c.text((24,y+54),sub,11,color=MUTED)
        c.asset(slug,(286,y+2,336,y+91))
        c.icon('arrow',359,y+36,16,MUTED)
        if y<676:c.line([(24,y+98),(378,y+98)],LINE,.7)
    c.icon('plus',100,805,18);c.text((128,807),'Enter details manually',13,'Medium')
    c.home();c.save('04-catalog-first');return c

def board(screens):
    labels=[('01','Quick add','A smaller tray. Zero decorative assets.'),('02','Collector’s desk','Useful illustration. Clear two-photo setup.'),('03','Camera first','Skip the chooser. Start capturing.'),('04','Catalog first','Make search the easiest way in.')]
    b=Canvas(1840,1148,'#E8E5DD')
    b.text((48,35),'TimeBox / Add a watch',25,'SemiBold')
    b.text((48,78),'Four directions for a simpler, more intentional entry point.',16,color=MUTED)
    b.text((1792,44),'Design exploration · 02 Jan 2027',11,'mono',MUTED,'rt')
    for i,(c,(num,title,desc)) in enumerate(zip(screens,labels)):
        x=48+i*444
        b.text((x,135),num,12,'mono',GREEN)
        b.text((x+31,130),title,23,'SemiBold')
        b.text((x,168),desc,13,color=MUTED)
        # Minimal dark phone rim and screen, without glossy device decoration.
        b.rect((x-5,210,x+407,1094),'#243027',47)
        mask=Image.new('L',(W*S,H*S));ImageDraw.Draw(mask).rounded_rectangle((0,0,W*S-1,H*S-1),42*S,fill=255)
        a=c.im.copy();a.putalpha(mask);b.im.alpha_composite(a,(round(x*S),215*S))
    b.im.resize((2760,1722),Image.Resampling.LANCZOS).convert('RGB').save(OUT/'comparison.jpg',quality=94)
    for start,name in [(0,'options-01-02'),(2,'options-03-04')]:
        pair=Canvas(940,1108,'#E8E5DD')
        for j in range(2):
            i=start+j;x=48+j*444;num,title,desc=labels[i]
            pair.text((x,35),num,12,'mono',GREEN);pair.text((x+31,30),title,23,'SemiBold')
            pair.text((x,68),desc,13,color=MUTED)
            pair.rect((x-5,110,x+407,994),'#243027',47)
            a=screens[i].im.copy();a.putalpha(mask);pair.im.alpha_composite(a,(x*S,115*S))
        pair.text((48,1035),'TimeBox / Add a watch — design exploration',13,color=MUTED)
        if start==2:pair.text((48,1062),'Camera content is illustrative. These are proposed screens, not app captures.',11,color=MUTED)
        pair.im.resize((1410,1662),Image.Resampling.LANCZOS).convert('RGB').save(OUT/(name+'.jpg'),quality=94)

if __name__=='__main__':
    screens=[quick(),desk(),camera(),catalog()]
    board(screens)
    print('Rendered four concepts and comparison boards to',OUT)
