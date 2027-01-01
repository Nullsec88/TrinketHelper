"""Pictures of the living themes in the pretend game.  python3 tests/livepic.py out.png theme,theme 'lua' [columns] [crop height]
Each theme gets one picture per step; steps are split by ';;' and run one after the other."""
import os,sys,re,math,functools; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0,ROOT+'/tests')
from lupa import lua51; from PIL import Image,ImageDraw,ImageFont,ImageChops; from letters import width as LW,adv
K=2; PP=1.167; A=ROOT+'/TrinketHelper/art/'; OX,OY=22,30; W,H=int(os.environ.get('W',352)),int(os.environ.get('H',330))
REAL=os.environ.get('ICONS')
@functools.lru_cache(None)
def art(n): return Image.open(A+n+('.tga' if not n.endswith('.tga') else '')).convert('RGBA')
@functools.lru_cache(None)
def icon(i):
    if REAL:
        P=[(18+81*c,14+85*r) for r in(0,1) for c in range(6)][:10]; x,y=P[[9,7,6,1,4,3,0,2,5,8][(i-1)%10]]; return Image.open(REAL).convert('RGBA').crop((x+6,y+6,x+67,y+67))
    import colorsys; im=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(im); c=[int(v*255) for v in colorsys.hsv_to_rgb((i*.137)%1,.75,.75)]; d.rectangle((0,0,64,64),fill=tuple(v//3 for v in c)+(255,)); d.ellipse((10,10,54,54),fill=tuple(c)+(255,)); return im
def tex(n):
    n=str(n)
    if 'art\\' in n: return art(n.split('\\')[-1])
    try: return icon(int(float(n)))
    except ValueError: return Image.new('RGBA',(8,8),(60,60,60,255))
PT={'LEFT':(0,.5),'RIGHT':(1,.5),'TOP':(.5,0),'BOTTOM':(.5,1),'CENTER':(.5,.5),'TOPLEFT':(0,0),'TOPRIGHT':(1,0),'BOTTOMLEFT':(0,1),'BOTTOMRIGHT':(1,1)}
LO={'BACKGROUND':0,'BORDER':1,'ARTWORK':2,'OVERLAY':3,'HIGHLIGHT':9}; SO={'BACKGROUND':0,'LOW':1,'MEDIUM':2,'HIGH':3,'DIALOG':4,'TOOLTIP':5}
def warp(im,cx,cy,w,h,rot,size):   # im drawn with its middle at cx,cy (pixels), turned anticlockwise, on a canvas of that size
    x0=max(0,int(cx-(w+h)/2-2)); y0=max(0,int(cy-(w+h)/2-2)); x1=min(size[0],int(cx+(w+h)/2+3)); y1=min(size[1],int(cy+(w+h)/2+3))
    if not rot: x0=max(0,int(cx-w/2-1)); x1=min(size[0],int(cx+w/2+2)); y0=max(0,int(cy-h/2-1)); y1=min(size[1],int(cy+h/2+2))
    if x1<=x0 or y1<=y0: return None
    f=max(1,min(8,int(min(im.width/max(w,1),im.height/max(h,1)))))
    if f>1: im=im.reduce(f)
    sx,sy=im.width/w,im.height/h; c,s=math.cos(rot),math.sin(rot); ox,oy=x0+.5-cx,y0+.5-cy
    # screen (y down) -> picture, for an anticlockwise turn
    a,b=c*sx,-s*sx; d,e=s*sy,c*sy
    return im.convert('RGBa').transform((x1-x0,y1-y0),Image.AFFINE,(a,b,a*ox+b*oy+im.width/2-(a+b)/2,d,e,d*ox+e*oy+im.height/2-(d+e)/2),Image.BILINEAR).convert('RGBA'),x0,y0
def draw(G):
    img=Image.new('RGBA',(W*K,H*K),(96,104,92,255)); cache={}
    def font(o): f=o.r['SetFont']; return ImageFont.truetype(A+f[1].split('\\')[-1],round(math.ceil(f[2]*PP)/PP*K))
    clean=lambda t:re.sub(r'\|c[0-9a-f]{8}|\|r','',t)
    def LTW(o,t): f=o.r['SetFont']; return LW(clean(t),f[1].split('\\')[-1],f[2],PP)*K
    def rect(o):
        if o.idx in cache: return cache[o.idx]
        if o.name=='UIParent': return (0,0,1100,700)
        if o.name=='TrinketDeckFrame': cache[o.idx]=(OX,OY,o.w,o.h); return cache[o.idx]
        w,h=o.w,o.h
        if o.kind=='FontString':
            if not o.r['SetFont']: return (0,0,1,1)
            w=w or LTW(o,str(o.text if o.text is not None else ''))/K; h=h or o.r['SetFont'][2]
        xs,ys={},{}
        for i in range(1,len(o.pts)+1):
            a=[o.pts[i][k] for k in range(1,len(o.pts[i])+1)]; pt=a[0]; rel=o.parent; rp=pt; rest=a[1:]
            if rest and not isinstance(rest[0],(int,float,str)): rel=rest.pop(0)
            if rest and isinstance(rest[0],str): rp=rest.pop(0)
            off=(rest+[0,0])[:2]; r=rect(rel); fx,fy=PT[rp]; X=r[0]+r[2]*fx+off[0]; Y=r[1]+r[3]*fy-off[1]; xs[PT[pt][0]]=X; ys[PT[pt][1]]=Y
            if pt in('LEFT','RIGHT'): ys.setdefault(.5,Y)
        def ax(d,size):
            if 0 in d and 1 in d: return d[0],d[1]-d[0]
            size=size or 0; k=next(iter(d))
            for q in(0,1,.5):
                if q in d: k=q; break
            return d[k]-size*k,size
        if not xs: return (0,0,0,0)
        x,w2=ax(xs,w); y,h2=ax(ys,h); cache[o.idx]=(x,y,w2,h2); return cache[o.idx]
    def vis(o):
        while o is not None:
            if not o.shown: return False
            o=o.parent
        return True
    def strata(f):
        while f is not None:
            if f.strata: return SO[f.strata]
            f=f.parent
        return 2
    objs=[G.ALLFRAMES[i] for i in range(1,len(G.ALLFRAMES)+1)]
    dr=[o for o in objs if o.kind in('Texture','FontString','Line') and o.layer!='HIGHLIGHT' and o.parent and vis(o) and o.parent.name not in('Minimap','TrinketDeckMinimapButton')]
    dr.sort(key=lambda o:(strata(o.parent),o.parent.GetFrameLevel(o.parent),LO[o.layer],o.kind=='FontString',o.sub,o.idx)); n=0
    for o in dr:
        al=o.r['SetAlpha'][1] if o.r['SetAlpha'] else 1; q=o.parent
        while q:
            if q.r and q.r['SetAlpha']: al*=q.r['SetAlpha'][1]
            q=q.parent
        if al<=.003: continue
        vc=o.r['SetVertexColor']; col=tuple(vc[i] for i in(1,2,3)) if vc else (1,1,1)
        if o.kind=='Line':
            n+=1; p=[]
            for e in(o['from'],o.to): r=rect(e[2]); f=PT[e[1]]; p.append(((r[0]+r[2]*f[0]+e[3])*K,(r[1]+r[3]*f[1]-e[4])*K))
            (x1,y1),(x2,y2)=p; m=int(o.thick*K)+3; bx=(int(max(0,min(x1,x2)-m)),int(max(0,min(y1,y2)-m)),int(min(W*K,max(x1,x2)+m)),int(min(H*K,max(y1,y2)+m)))
            if bx[2]<=bx[0] or bx[3]<=bx[1]: continue
            z=Image.new('L',((bx[2]-bx[0])*3,(bx[3]-bx[1])*3)); ImageDraw.Draw(z).line([((x1-bx[0])*3,(y1-bx[1])*3),((x2-bx[0])*3,(y2-bx[1])*3)],fill=int(255*min(1,al)),width=max(1,round(o.thick*K*3))); z=z.reduce(3)
            lay=Image.new('RGBA',z.size,tuple(int(255*min(1,c)) for c in col)+(0,)); lay.putalpha(z); X,Y=bx[0],bx[1]
        else:
            x,y,w,h=rect(o)
            if o.kind=='FontString':
                t=clean(str(o.text if o.text is not None else ''))
                if not t or not o.r['SetFont']: continue
                f=font(o); c=o.r['SetTextColor']; c=tuple(int(255*c[i]) for i in(1,2,3)) if c else (255,210,0); lines=[t]
                if o.wraps:
                    lines=['']
                    for wd in t.split(' '):
                        if LTW(o,(lines[-1]+' '+wd).strip())>w*K: lines.append(wd)
                        else: lines[-1]=(lines[-1]+' '+wd).strip()
                lay=Image.new('RGBA',img.size); d=ImageDraw.Draw(lay); ol=o.r['SetFont'][3]=='OUTLINE'; asc,desc=f.getmetrics()
                for i,ln in enumerate(lines):
                    j=o.r['SetJustifyH'][1] if o.r['SetJustifyH'] else 'CENTER'; X=x*K+({'CENTER':(w*K-LTW(o,ln))/2,'RIGHT':w*K-LTW(o,ln)}.get(j,0)); Y=(y+h/2)*K-(asc+desc)/2+i*o.r['SetFont'][2]*1.15*K
                    d.text((X+K/2,Y+K/2),ln,font=f,fill=(0,0,0,220),stroke_width=K if ol else 0,stroke_fill=(0,0,0,255)); d.text((X,Y),ln,font=f,fill=c+(255,))
                if al<1: lay.putalpha(lay.getchannel('A').point(lambda v:int(v*al)))
                img.alpha_composite(lay); continue
            if w<=0 or h<=0 or o.tex is None: continue
            n+=1; im=tex(o.tex); tc=o.r['SetTexCoord']; m=o.r['SetTextureSliceMargins']
            if tc and not o.wrap:
                l,r,t,b=[tc[i] for i in(1,2,3,4)]; fl=t>b
                if fl: t,b=b,t
                im=im.crop((round(l*im.width),round(t*im.height),max(round(l*im.width)+1,round(r*im.width)),max(round(t*im.height)+1,round(b*im.height))))
                if fl: im=im.transpose(Image.FLIP_TOP_BOTTOM)
            if m:
                w1,h1=max(1,round(w*K)),max(1,round(h*K)); l,tp,rr,bt=m[1],m[2],m[3],m[4]; q=min(1,w/(l+rr),h/((tp+bt) or 1e-6)); res=Image.new('RGBA',(w1,h1)); sx=[0,l,im.width-rr,im.width]; sy=[0,tp,im.height-bt,im.height]; dx=[0,int(l*q*K),w1-int(rr*q*K),w1]; dy=[0,int(tp*q*K),h1-int(bt*q*K),h1]
                for a in range(3):
                    for b in range(3):
                        if dx[a+1]>dx[a] and dy[b+1]>dy[b] and sx[a+1]>sx[a] and sy[b+1]>sy[b]: res.paste(im.crop((sx[a],sy[b],sx[a+1],sy[b+1])).resize((dx[a+1]-dx[a],dy[b+1]-dy[b]),Image.LANCZOS),(dx[a],dy[b]))
                im=res
            got=warp(im,(x+w/2)*K,(y+h/2)*K,w*K,h*K,o.rot or 0,img.size)
            if not got: continue
            lay,X,Y=got
            if col!=(1,1,1):
                ch=lay.split(); lay=Image.merge('RGBA',[c.point(lambda v,k=k:min(255,int(v*k))) for c,k in zip(ch,col)]+[ch[3]])
            if o.r['SetDesaturated'] and o.r['SetDesaturated'][1]: a=lay.getchannel('A'); lay=lay.convert('L').convert('RGBA'); lay.putalpha(a)
            al2=lay.getchannel('A')
            if al<1: al2=al2.point(lambda v:int(v*al))
            for j in range(1,(len(o.masks) if o.masks else 0)+1):
                mm=o.masks[j]; r=rect(mm); z=Image.new('L',lay.size)
                if mm.tex and r[2]>0 and r[3]>0:
                    g=warp(tex(mm.tex),(r[0]+r[2]/2)*K-X,(r[1]+r[3]/2)*K-Y,r[2]*K,r[3]*K,mm.rot or 0,lay.size)
                    if g: z.paste(g[0].getchannel('A'),(g[1],g[2]))
                al2=ImageChops.multiply(al2,z)
            lay.putalpha(al2)
        bm=o.r['SetBlendMode']
        if bm and bm[1]=='ADD':
            box=(X,Y,X+lay.width,Y+lay.height); a=lay.getchannel('A'); img.paste(ImageChops.add(img.crop(box).convert('RGB'),ImageChops.multiply(lay.convert('RGB'),Image.merge('RGB',(a,a,a)))).convert('RGBA'),(X,Y))
        else: img.alpha_composite(lay,(X,Y))
    return img,n
def game(style,first=''):
    L=lua51.LuaRuntime(); L.execute('ARTFILES={}'); [L.execute(f"ARTFILES['{f}']=true ARTFILES['{f.replace('.tga','')}']=true") for f in os.listdir(A)]
    L.globals().LETTERS=LW; r=lambda p:L.execute(open(p).read()); L.execute('PAINTALL=true'); r('tests/stub.lua'); L.execute(f"TrinketHelperDB={{style='{style}',toured=true}} math.randomseed(4) GetItemIcon=nil"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua')
    if REAL: L.execute('C_Item.GetItemIconByID=function(i) return i end')
    L.execute('Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD") TrinketHelperCharDB.style=STYLE Run(1)'); return L
if __name__=='__main__':
    out,styles,steps=sys.argv[1],sys.argv[2].split(','),sys.argv[3].split(';;'); rows=[]
    for s in styles:
        L=game(s); a=[]
        for code in steps: L.execute(code); i,n=draw(L.globals()); a.append(i); print(s,n,end='  ',flush=True)
        o=Image.new('RGB',(sum(i.width for i in a),a[0].height)); x=0
        for i in a: o.paste(i.convert('RGB'),(x,0)); x+=i.width
        rows.append(o)
    c=int(sys.argv[4]) if len(sys.argv)>4 else 1; o=Image.new('RGB',(rows[0].width*c,rows[0].height*((len(rows)+c-1)//c)))
    for k,r in enumerate(rows): o.paste(r,(k%c*r.width,k//c*r.height))
    o.save(out); print(o.size)
