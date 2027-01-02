"""TimeBox scan proposals. Uses bundled artwork/fonts; never edits app source."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math

OUT = Path(__file__).resolve().parent
ROOT = OUT.parents[2]
FONTS = ROOT / 'apps/ios/WatchApp/Resources/Fonts'
ASSETS = ROOT / 'apps/ios/WatchApp/Resources/Assets.xcassets'
S, W, H = 3, 402, 874
WATCH = 'watch-cartier-santos-medium'
PALETTES = {
    'light': dict(bg='#F5F2EB', surface='#FFFEFB', secondary='#ECEDE4', ink='#18261E', muted='#61685E', line='#D7DACF', accent='#006039', button='#006039', neutral='#E8E6DF', spotlight='#FFFFFF'),
    'dark': dict(bg='#101A15', surface='#1C2A21', secondary='#233129', ink='#F4F3E9', muted='#B5BFB4', line='#36453A', accent='#3DDC97', button='#006039', neutral='#292C2A', spotlight='#314A3B')
}

def f(size, weight='Regular'):
    family = {'mono': 'JetBrainsMono-Medium', 'serif': 'InstrumentSerif-Regular'}.get(weight, 'Inter-' + weight)
    return ImageFont.truetype(str(FONTS / (family + '.ttf')), round(size*S))

def rgb(c):
    return tuple(int(c[i:i+2],16) for i in (1,3,5))

class Canvas:
    def __init__(self, mode='light', w=W, h=H):
        self.p = PALETTES[mode]
        self.mode, self.w, self.h = mode, w, h
        self.im = Image.new('RGBA', (round(w*S), round(h*S)), self.p['bg'])
        self.d = ImageDraw.Draw(self.im)
    def rect(self, b, fill, r=0, outline=None, width=1):
        self.d.rounded_rectangle(tuple(round(v*S) for v in b),round(r*S),fill=fill,outline=outline,width=max(1,round(width*S)))
    def line(self, pts, fill=None, width=1):
        self.d.line([(round(x*S),round(y*S)) for x,y in pts],fill=fill or self.p['line'],width=max(1,round(width*S)),joint='curve')
    def ellipse(self, b, fill=None, outline=None, width=1):
        self.d.ellipse(tuple(round(v*S) for v in b),fill,outline,max(1,round(width*S)))
    def text(self, xy, t, size=16, weight='Regular', color=None, anchor='lt'):
        self.d.text(tuple(round(v*S) for v in xy),t,font=f(size,weight),fill=color or self.p['ink'],anchor=anchor,spacing=round(5*S))
    def center(self, y, t, size=16, weight='Regular', color=None):
        self.text((self.w/2,y),t,size,weight,color,'mt')
    def wrap(self, text, x, y, maxw, size=16, weight='Regular', color=None, lineheight=None, center=False):
        lines=[]
        for paragraph in text.split('\n'):
            line=''
            for word in paragraph.split():
                trial=(line+' '+word).strip()
                if self.d.textlength(trial,font=f(size,weight))/S > maxw and line:
                    lines.append(line);line=word
                else:line=trial
            lines.append(line)
        lh=lineheight or size*1.4
        for i,line in enumerate(lines):
            self.text((x+maxw/2 if center else x,y+i*lh),line,size,weight,color,'mt' if center else 'lt')
        return y+len(lines)*lh
    def icon(self, name, x, y, size=22, color=None):
        ink=color or self.p['ink'];k=size/24
        def l(points,w=1.7):self.line([(x+a*k,y+b*k) for a,b in points],ink,w*k)
        def e(b):self.ellipse(tuple([x+b[0]*k,y+b[1]*k,x+b[2]*k,y+b[3]*k]),outline=ink,width=1.7*k)
        if name=='close':l([(6,6),(18,18)]);l([(18,6),(6,18)])
        elif name=='back':l([(15,4),(7,12),(15,20)])
        elif name=='chevron':l([(9,5),(16,12),(9,19)])
        elif name=='right':l([(3,12),(21,12)]);l([(15,6),(21,12),(15,18)])
        elif name=='check':l([(4,12),(10,18),(21,6)],2)
        elif name=='plus':l([(12,4),(12,20)]);l([(4,12),(20,12)])
        elif name=='search':e([3,3,17,17]);l([(16,16),(22,22)])
        elif name=='story':
            l([(3,4),(10,4),(12,6),(14,4),(21,4),(21,20),(14,20),(12,22),(10,20),(3,20),(3,4)])
            l([(12,6),(12,22)])
        elif name=='box':
            l([(3,7),(12,2),(21,7),(21,18),(12,23),(3,18),(3,7),(12,12),(21,7)])
            l([(12,12),(12,23)]);l([(7.5,4.5),(16.5,9.5)])
        elif name=='paper':
            l([(5,2),(16,2),(21,7),(21,22),(5,22),(5,2)])
            l([(16,2),(16,7),(21,7)]);l([(9,12),(17,12)]);l([(9,16),(16,16)])
    def status(self):
        self.text((28,20),'9:41',15,'SemiBold')
        self.rect((145,12,257,43),'#080B09',18)
        for i in range(4):self.rect((313+i*4,31-i*2,315+i*4,36),self.p['ink'],.7)
        self.d.arc((336*S,24*S,353*S,40*S),205,335,fill=self.p['ink'],width=5)
        self.d.arc((340*S,28*S,349*S,38*S),205,335,fill=self.p['ink'],width=5)
        self.ellipse((343,34,345,36),self.p['ink'])
        self.rect((359,25,379,35),None,3,self.p['ink'],1)
        self.rect((361,27,376,33),self.p['ink'],1);self.rect((380,28,382,32),self.p['ink'],1)
    def home(self):self.rect((133,857,269,862),self.p['ink'],3)
    def chrome(self,back=False,close=True):
        self.status();self.home()
        if close:self.icon('close',354,64,24)
        if back:self.icon('back',22,64,24)
    def button(self,y,label,primary=True,arrow=False):
        self.rect((24,y,378,y+54),self.p['button'] if primary else self.p['neutral'],16)
        color='#FFFFFF' if primary else self.p['ink']
        tw=self.d.textlength(label,font=f(16,'SemiBold'))/S
        start=(W-tw-(28 if arrow else 0))/2
        self.text((start,y+18),label,16,'SemiBold',color)
        if arrow:self.icon('right',start+tw+9,y+17,20,color)
    def shadow(self,b,opacity=28,blur=12):
        layer=Image.new('RGBA',self.im.size)
        ImageDraw.Draw(layer).ellipse(tuple(round(v*S) for v in b),fill=(9,23,16,opacity))
        self.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur*S)))
        self.d=ImageDraw.Draw(self.im)
    def glow(self,cx,cy,rx,ry,strength=.7):
        # Studio illumination, not a colored halo or button effect.
        small=Image.new('RGBA',(self.w,self.h));p=small.load();color=rgb(self.p['spotlight'])
        for y in range(max(0,round(cy-ry*2)),min(self.h,round(cy+ry*2))):
            for x in range(max(0,round(cx-rx*2)),min(self.w,round(cx+rx*2))):
                alpha=int(255*strength*math.exp(-2*((x-cx)/rx)**2-2*((y-cy)/ry)**2))
                if alpha:p[x,y]=(*color,alpha)
        self.im.alpha_composite(small.resize(self.im.size,Image.Resampling.BICUBIC));self.d=ImageDraw.Draw(self.im)
    def asset(self,box,slug=WATCH,angle=0,opacity=1,shadow=True):
        a=Image.open(ASSETS/(slug+'.imageset')/(slug+'.png')).convert('RGBA');a=a.crop(a.getbbox())
        a.thumbnail((round((box[2]-box[0])*S),round((box[3]-box[1])*S)),Image.Resampling.LANCZOS)
        if angle:a=a.rotate(angle,Image.Resampling.BICUBIC,expand=True)
        if opacity<1:a.putalpha(a.getchannel('A').point(lambda v:round(v*opacity)))
        x=round((box[0]+box[2])*S/2-a.width/2);y=round((box[1]+box[3])*S/2-a.height/2)
        if shadow:
            layer=Image.new('RGBA',self.im.size);sh=Image.new('RGBA',a.size,(9,23,16,0));sh.putalpha(a.getchannel('A').point(lambda v:round(v*.14)))
            layer.alpha_composite(sh,(x+9*S,y+12*S));self.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(8*S)))
        self.im.alpha_composite(a,(x,y));self.d=ImageDraw.Draw(self.im)
    def spinner(self,x,y,size=18,angle=0):
        self.d.arc(tuple(round(v*S) for v in (x,y,x+size,y+size)),angle,angle+275,fill=self.p['accent'],width=round(1.8*S))
    def save(self,name):
        path=OUT/(name+'.png');self.im.convert('RGB').save(path)
        return path

def photo_card(back=False):
    c=Canvas('light',260,300)
    c.im=Image.new('RGBA',c.im.size,'#D8D3C8');c.d=ImageDraw.Draw(c.im)
    # This is a staged mock photo, never passed off as a collector's capture.
    for y in range(0,300,3):c.line([(0,y),(260,y)],'#D2CEC3',.28)
    if not back:c.asset((26,10,238,282),angle=-10)
    else:
        c.rect((89,22,172,272),'#A9ADA9',14)
        for y in range(28,271,13):c.line([(93,y),(168,y)],'#727E77',1.1)
        c.rect((54,87,207,220),'#C0C5C1',21)
        c.rect((65,97,197,211),'#A8AEA8',17)
        c.rect((73,104,189,203),None,14,'#858E86',.8)
        for x,y in [(79,111),(182,111),(79,196),(182,196)]:
            c.ellipse((x-3,y-3,x+3,y+3),'#8A928B');c.line([(x-2,y-1),(x+2,y+1)],'#545F55',.7)
        c.text((132,140),'Caseback',12,'Medium','#636E64','mt')
        c.text((132,161),'Sample photo',8,'mono','#6F7970','mt')
    mask=Image.new('L',c.im.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,c.im.width-1,c.im.height-1),22*S,fill=255)
    c.im.putalpha(mask);return c.im

FRONT=photo_card();BACK=photo_card(True)

def paste_photo(c,img,x,y,w,h,angle=0):
    a=img.resize((round(w*S),round(h*S)),Image.Resampling.LANCZOS)
    if angle:a=a.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    layer=Image.new('RGBA',c.im.size);sh=Image.new('RGBA',a.size,(9,23,16,0));sh.putalpha(a.getchannel('A').point(lambda v:round(v*.16)))
    layer.alpha_composite(sh,(round(x*S+5*S),round(y*S+12*S)))
    c.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(13*S)))
    c.im.alpha_composite(a,(round(x*S),round(y*S)));c.d=ImageDraw.Draw(c.im)

def reading(mode='light',phase=.45):
    c=Canvas(mode);c.glow(190,422,250,260,.6);c.chrome()
    c.center(113,'Reading your watch.',30,'SemiBold')
    c.center(160,'Every detail has a story.',16,color=c.p['muted'])
    paste_photo(c,BACK,229,263,115,142,-9)
    paste_photo(c,FRONT,48,245,260,315,5)
    # Soft optical pass over the photograph; decorative, not measured progress.
    yy=282+phase*238
    layer=Image.new('RGBA',c.im.size);d=ImageDraw.Draw(layer)
    for j in range(28):
        alpha=int(22*math.sin(math.pi*j/28))
        d.line((66*S,round((yy+j)*S),296*S,round((yy+j)*S)),fill=(255,255,255,alpha),width=S)
    c.im.alpha_composite(layer);c.d=ImageDraw.Draw(c.im)
    c.rect((80,579,192,613),c.p['surface'],17)
    c.icon('check',92,588,15,c.p['accent']);c.text((115,589),'Front',12,'Medium')
    c.rect((201,579,321,613),c.p['surface'],17)
    c.icon('check',213,588,15,c.p['accent']);c.text((236,589),'Caseback',12,'Medium')
    c.spinner(101,661,18,round(phase*360));c.text((131,661),'Finding its identity',17,'Medium')
    c.center(695,'Looking at your two photos together.',14,color=c.p['muted'])
    c.center(792,'Cancel',15,'Medium',c.p['muted'])
    return c

FACT='In 1904, a pilot’s wish inspired the Santos:\nread the time without letting go.'

def reveal(mode='light'):
    c=Canvas(mode);c.glow(202,435,220,245,.7);c.chrome()
    c.center(108,'Cartier Santos',32,'SemiBold');c.center(145,'Medium',32,'SemiBold')
    c.wrap(FACT,24,195,354,15.5,color=c.p['muted'],lineheight=23,center=True)
    c.shadow((132,585,288,607),22,15);c.asset((91,271,311,593))
    c.center(621,'Model identified · Reference unconfirmed',11.5,color=c.p['muted'])
    c.line([(24,654),(378,654)])
    for x,label,value in [(24,'Case','Steel'),(145,'Movement','Automatic'),(285,'Dial','White')]:
        c.text((x,669),label,11,color=c.p['muted']);c.text((x,688),value,14,'Medium')
    c.line([(24,719),(378,719)])
    c.text((24,735),'Why this match',13,'Medium');c.icon('chevron',357,733,17,c.p['muted'])
    c.button(772,'Find the price',arrow=True)
    return c

def listing(c,x,y,w,h,angle=0):
    tile=Canvas(c.mode,w,h);tile.im=Image.new('RGBA',tile.im.size,c.p['surface']);tile.d=ImageDraw.Draw(tile.im)
    tile.asset((w*.24,18,w*.76,h*.63),shadow=False)
    tile.rect((16,h-47,w-16,h-40),c.p['secondary'],3)
    tile.rect((16,h-29,w-38,h-22),c.p['secondary'],3)
    mask=Image.new('L',tile.im.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,tile.im.width-1,tile.im.height-1),16*S,fill=255)
    tile.im.putalpha(mask);a=tile.im.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    layer=Image.new('RGBA',c.im.size);sh=Image.new('RGBA',a.size,(9,23,16,0));sh.putalpha(a.getchannel('A').point(lambda v:round(v*.1)))
    layer.alpha_composite(sh,(round(x*S),round((y+8)*S)));c.im.alpha_composite(layer.filter(ImageFilter.GaussianBlur(12*S)))
    c.im.alpha_composite(a,(round(x*S),round(y*S)));c.d=ImageDraw.Draw(c.im)

def searching(mode='light',phase=.4):
    c=Canvas(mode);c.glow(201,416,220,250,.65);c.chrome(back=True)
    c.center(112,'Finding its price.',32,'SemiBold')
    c.wrap('A closer look at what similar\nwatches are asking.',24,160,354,16,color=c.p['muted'],lineheight=24,center=True)
    listing(c,28,338,111,169,8)
    listing(c,265,323,107,168,-9)
    c.shadow((124,549,281,573),25,15)
    c.asset((111,256,291,548))
    c.center(598,'Cartier Santos Medium',17,'Medium')
    c.spinner(79,654,18,round(phase*360));c.text((108,654),'Comparing available listings',15,'Medium')
    c.center(687,'This may take a moment.',14,color=c.p['muted'])
    c.center(792,'Cancel search',15,'Medium',c.p['muted'])
    return c

def price(mode='light'):
    c=Canvas(mode);c.glow(201,284,194,190,.65);c.chrome(back=True)
    c.center(112,'Cartier Santos Medium',23,'SemiBold')
    c.asset((140,174,262,357))
    c.center(401,'Estimated from similar watches',14,color=c.p['muted'])
    c.center(432,'$5,600–$6,700',36,'Medium')
    c.center(489,'Typical asking price  $6,150',12,'mono',c.p['muted'])
    c.rect((48,542,354,546),c.p['secondary'],2)
    c.rect((89,542,309,546),c.p['accent'],2)
    c.rect((201,535,205,553),c.p['ink'],2)
    c.text((48,562),'$5,600',11,'mono',c.p['muted'])
    c.text((354,562),'$6,700',11,'mono',c.p['muted'],'rt')
    c.center(603,'Based on 18 asking-price listings',13,color=c.p['muted'])
    c.line([(24,644),(378,644)])
    c.text((24,665),'Reference not confirmed',14,'Medium')
    c.text((24,688),'Add it for a more specific estimate.',12,color=c.p['muted'])
    c.icon('plus',353,671,20,c.p['accent'])
    c.line([(24,724),(378,724)])
    c.text((24,740),'See the price evidence',13,'Medium');c.icon('chevron',357,737,17,c.p['muted'])
    c.button(782,'Continue',arrow=True)
    return c

def ownership(mode='light'):
    c=Canvas(mode);c.chrome(back=True)
    c.text((24,116),'Make it yours.',32,'SemiBold')
    c.asset((26,182,85,267),shadow=False)
    c.text((108,192),'Cartier Santos',20,'SemiBold');c.text((108,218),'Medium',20,'SemiBold')
    c.text((108,248),'Details are optional.',13,color=c.p['muted'])
    c.line([(24,290),(378,290)])
    c.rect((24,316,378,409),c.p['surface'],16)
    c.text((42,332),'What did you pay?',13,color=c.p['muted'])
    c.text((42,361),'$5,200',28,'Medium');c.text((358,371),'USD',12,'mono',c.p['muted'],'rt')
    c.text((24,445),'Condition',15,'Medium')
    for x,w,label,active in [(24,84,'Unworn',False),(116,92,'Excellent',True),(216,76,'Good',False),(300,78,'Fair',False)]:
        c.rect((x,477,x+w,521),c.p['button'] if active else c.p['neutral'],22)
        c.text((x+w/2,492),label,13,'Medium','#FFFFFF' if active else c.p['ink'],'mt')
    for x,label,ico in [(24,'Box','box'),(207,'Papers','paper')]:
        c.rect((x,550,x+171,611),c.p['surface'],16);c.icon(ico,x+17,570,20)
        c.text((x+48,573),label,15,'Medium');c.icon('check',x+137,570,20,c.p['accent'])
    c.line([(24,646),(378,646)])
    c.icon('story',25,669,22);c.text((61,672),'Add its story',16,'Medium');c.icon('plus',354,669,21,c.p['muted'])
    c.line([(24,715),(378,715)])
    c.button(782,'Save to collection')
    return c

def saved(mode='light'):
    c=Canvas(mode);c.glow(201,369,220,250,.7);c.chrome(close=False)
    c.center(113,'A good addition.',32,'SemiBold')
    c.center(162,'Cartier Santos Medium',16,color=c.p['muted'])
    c.shadow((120,517,285,540),22,16);c.asset((97,228,305,520))
    c.ellipse((289,280,323,314),c.p['accent']);c.icon('check',297,288,18,'#FFFFFF' if mode=='light' else '#101A15')
    c.center(576,'Your collection value',14,color=c.p['muted'])
    c.center(607,'$24,650',49,'serif')
    c.center(673,'4 watches · Updated just now',12,color=c.p['muted'])
    c.button(716,'See my collection',arrow=True);c.button(782,'Scan another',primary=False)
    return c

SCREENS=[('01-reading','Read',reading),('02-reveal','Reveal',reveal),('03-price-search','Find price',searching),('04-price-result','Price result',price),('05-ownership','Ownership',ownership),('06-saved','Saved',saved)]

def phone(board,im,x,y,w=340):
    h=w*H/W
    # Deliberately minimal presentation frame, not product UI.
    shadow=Image.new('RGBA',board.im.size)
    ImageDraw.Draw(shadow).rounded_rectangle((round((x-1)*S),round((y+10)*S),round((x+w+1)*S),round((y+h+10)*S)),round(35*S),fill=(13,28,20,22))
    board.im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(14*S)))
    a=im.resize((round(w*S),round(h*S)),Image.Resampling.LANCZOS)
    mask=Image.new('L',a.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,a.width-1,a.height-1),round(34*S),fill=255)
    a.putalpha(mask);board.im.alpha_composite(a,(round(x*S),round(y*S)));board.d=ImageDraw.Draw(board.im)

def board(mode,part,screens):
    c=Canvas(mode,1188,1064)
    c.im=Image.new('RGBA',c.im.size,'#E7E8DF' if mode=='light' else '#0B120E');c.d=ImageDraw.Draw(c.im)
    c.text((40,35),'TimeBox / Scan experience',17,'SemiBold')
    c.text((1148,39),'Design proposal · Sample data',12,color=c.p['muted'],anchor='rt')
    c.text((40,78),'A little discovery. A lot more desire.' if part==1 else 'The value, then the personal touch.',31,'SemiBold')
    c.text((40,124),'Read  →  Reveal  →  Find price' if part==1 else 'Price result  →  Ownership  →  Saved',14,color=c.p['muted'])
    labels = [
        ('The inspection','Your two photos become an object of focus.','A soft light pass gives the wait some life.'),
        ('The reveal','Full watch. Equal-weight name. A real story.','The fact lives directly beneath the name.'),
        ('The search','A dedicated pause before the price arrives.','No save action competing with the search.'),
        ('The value','Range first when the reference is uncertain.','Evidence stays one tap away.'),
        ('The ownership','A short, considered moment to make it yours.','Optional details. One clear save action.'),
        ('The arrival','The watch settles into your collection.','A new total, with a quiet moment of delight.')]
    for j,(i,screen) in enumerate(screens):
        x=40+j*388
        phone(c,screen.im,x,176,332)
        title,sub,sub2=labels[i]
        c.text((x,930),f'{i+1:02d}  {title}',17,'SemiBold')
        c.text((x,960),sub,12.5,color=c.p['muted'])
        c.text((x,982),sub2,12.5,color=c.p['muted'])
    c.text((40,1034),'Proposed layouts, not screenshots of the running app. Prices and photo composites are illustrative.',11,color=c.p['muted'])
    c.im.convert('RGB').resize((2376,2128),Image.Resampling.LANCZOS).save(OUT/f'{mode}-storyboard-{part}.jpg',quality=94)

def main():
    for mode in ('light','dark'):
        rendered=[]
        for i,(slug,title,fn) in enumerate(SCREENS):
            screen=fn(mode);screen.save(f'{mode}-{slug}');rendered.append((i,screen))
        board(mode,1,rendered[:3]);board(mode,2,rendered[3:])
    # A small, deliberately non-blocking loop of the optical pass.
    frames=[]
    for i in range(28):
        im=reading('light',i/27).im.convert('RGB').resize((402,874),Image.Resampling.LANCZOS)
        frames.append(im.quantize(colors=192))
    frames[0].save(OUT/'reading-motion.gif',save_all=True,append_images=frames[1:],duration=85,loop=0,optimize=True)
    print('Rendered twelve proposal screens, four storyboards, and the reading motion study.')

if __name__=='__main__':main()
