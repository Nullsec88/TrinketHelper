import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import re, sys, math; from lupa import lua51; from PIL import Image, ImageDraw, ImageFont, ImageChops
sys.path.insert(0,ROOT+'/tests'); from letters import width as LW, adv; PP=1.167; K=2; A=ROOT+'/TrinketHelper/art/'
def scene(lua,out,crop):
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read())
    import os; L.execute('ARTFILES={}'); [L.execute(f"ARTFILES['{f}']=true ARTFILES['{f.replace('.tga','')}']=true") for f in os.listdir(A)]
    L.globals().LETTERS=LW; r(ROOT+'/tests/stub.lua'); i=lua.index('} ')+2; L.execute(lua[:i]); r(ROOT+'/TrinketHelper/Changelog.lua'); r(ROOT+'/TrinketHelper/TrinketHelper.lua'); L.execute(lua[i:]); G=L.globals()
    W,H=1100,700; img=Image.new('RGBA',(W*K,H*K),(150,88,74,255))
    P={'LEFT':(0,.5),'RIGHT':(1,.5),'TOP':(.5,0),'BOTTOM':(.5,1),'CENTER':(.5,.5),'TOPLEFT':(0,0),'TOPRIGHT':(1,0),'BOTTOMLEFT':(0,1),'BOTTOMRIGHT':(1,1)}
    cache={}
    def font(o):
        f=o.r['SetFont']; return ImageFont.truetype(A+f[1].split('\\')[-1],round(math.ceil(f[2]*PP)/PP*K))
    def LTW(o,t): t=re.sub(r'\|c[0-9a-f]{8}|\|r','',t); f=o.r['SetFont']; return LW(t,f[1].split('\\')[-1],f[2],PP)*K
    def natural(o):
        w,h=o.w,o.h
        if o.kind=='FontString':
            if not o.r['SetFont']: return (1,1)
            t=re.sub(r'\|c[0-9a-f]{8}|\|r','',str(o.text if o.text is not None else '')); f=font(o); w=w or LTW(o,t)/K; h=h or o.r['SetFont'][2]
        return w,h
    def rect(o):
        if o.idx in cache: return cache[o.idx]
        if o.name=='UIParent': return (0,0,W,H)
        if o.name=='TrinketDeckFrame': res=(crop[0],crop[1],o.w,o.h); cache[o.idx]=res; return res
        w,h=natural(o); xs={};ys={}
        for i in range(1,len(o.pts)+1):
            a=list(o.pts[i][k] for k in range(1,len(o.pts[i])+1)); pt=a[0]; rel=o.parent; rp=pt; off=[]
            rest=a[1:]
            if rest and not isinstance(rest[0],(int,float,str)): rel=rest.pop(0)
            if rest and isinstance(rest[0],str): rp=rest.pop(0)
            off=(rest+[0,0])[:2]; rr=rect(rel); fx,fy=P[rp]
            X=rr[0]+rr[2]*fx+off[0]; Y=rr[1]+rr[3]*fy-off[1]; xs[P[pt][0]]=X; ys[P[pt][1]]=Y
            if pt in('LEFT','RIGHT'): ys.setdefault(.5,Y)
        def ax(d,size):
            if 0 in d and 1 in d: return d[0],d[1]-d[0]
            size=size or 0; k=next(iter(d)); 
            for q in (0,1,.5):
                if q in d: k=q;break
            return d[k]-size*k,size
        if not xs: return (0,0,0,0)
        x,w2=ax(xs,w); y,h2=ax(ys,h); cache[o.idx]=(x,y,w2,h2); return cache[o.idx]
    def tex(name):
        n=str(name)
        if 'art\\' in n: return Image.open(A+n.split('\\')[-1]+'.tga').convert('RGBA')
        try: i=int(float(n))
        except:
            im=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(im); w=(235,230,215,255) # the game's own skull, drawn simply
            d.ellipse((8,4,56,46),fill=w); d.rectangle((20,40,44,58),fill=w); d.ellipse((16,20,29,35),fill=(30,20,20,255)); d.ellipse((35,20,48,35),fill=(30,20,20,255)); d.line((28,48,28,58),fill=(30,20,20,255),width=3); d.line((36,48,36,58),fill=(30,20,20,255),width=3); return im
        im=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(im); import colorsys
        c=[int(v*255) for v in colorsys.hsv_to_rgb((i*.137)%1,.75,.75)]; e=[min(255,v+90) for v in c]
        d.rectangle((0,0,64,64),fill=tuple(v//3 for v in c)+(255,)); d.ellipse((10,10,54,54),fill=tuple(c)+(255,)); d.polygon([(32,14),(48,32),(32,50),(16,32)],fill=tuple(e)+(255,)); return im
    objs=[G.ALLFRAMES[i] for i in range(1,len(G.ALLFRAMES)+1)]
    def vis(o):
        while o is not None:
            if not o.shown: return False
            o=o.parent
        return True
    SO={'BACKGROUND':0,'LOW':1,'MEDIUM':2,'HIGH':3,'DIALOG':4,'FULLSCREEN_DIALOG':4.5,'TOOLTIP':5}
    def strata(f):
        while f is not None:
            if f.strata: return SO[f.strata]
            f=f.parent
        return 2
    LO={'BACKGROUND':0,'BORDER':1,'ARTWORK':2,'OVERLAY':3,'HIGHLIGHT':9}
    dr=[o for o in objs if o.kind in('Texture','FontString') and vis(o) and o.layer!='HIGHLIGHT' and o.parent and o.parent.name!='Minimap' and o.parent.name!='TrinketDeckMinimapButton']
    dr.sort(key=lambda o:(strata(o.parent),o.parent.GetFrameLevel(o.parent),LO[o.layer],o.kind=='FontString',o.sub,o.idx))
    for o in dr:
        al=o.r['SetAlpha'][1] if o.r['SetAlpha'] else 1
        q=o.parent
        while q:
            if q.r and q.r['SetAlpha']: al*=q.r['SetAlpha'][1]
            q=q.parent
        if al<=0: continue
        x,y,w,h=rect(o); X,Y,w1,h1=[int(round(v*K)) for v in (x,y,w,h)]
        if o.kind=='FontString':
            t=str(o.text if o.text is not None else ''); 
            if not t: continue
            f=font(o); fn=o.r['SetFont'][1].split('\\')[-1]; col=o.r['SetTextColor']; col=tuple(int(255*col[i]) for i in(1,2,3)) if col else (255,210,0); lay=Image.new('RGBA',img.size); d=ImageDraw.Draw(lay)
            lines=[t]
            if o.wraps:
                lines=['']
                for wd in t.split(' '):
                    if LTW(o,(lines[-1]+' '+wd).strip())>w1: lines.append(wd)
                    else: lines[-1]=(lines[-1]+' '+wd).strip()
            elif o.w:
                while LTW(o,t)/K>o.w+.5: t=t.rstrip('.')[:-1]+'...'
                lines=[t]
            sh=o.r['SetShadowColor']; so=o.r['SetShadowOffset']; ol=o.r['SetFont'][3]=='OUTLINE'; asc,desc=f.getmetrics(); px=math.ceil(o.r['SetFont'][2]*PP)
            for n,ln in enumerate(lines):
                x0=X+((w1-LTW(o,ln))/2 if o.r['SetJustifyH'] and o.r['SetJustifyH'][1]=='CENTER' else 0); y0=Y+h1/2-(asc+desc)/2+n*o.r['SetFont'][2]*1.15*K
                for ps in (0,1):
                    cx=x0
                    cols=[]; cur=None; pl=''; q=0
                    while q<len(ln):
                        if ln[q:q+2]=='|c': cur=tuple(int(ln[q+4+2*z:q+6+2*z],16) for z in range(3)); q+=10
                        elif ln[q:q+2]=='|r': cur=None; q+=2
                        else: pl+=ln[q]; cols.append(cur); q+=1
                    for ci,ch in enumerate(pl):
                        if ps==0:
                            if so and (so[1] or so[2]) and not (sh and sh[4]==0): d.text((cx+K,y0+K),ch,font=f,fill=(0,0,0,255),stroke_width=K if ol else 0,stroke_fill=(0,0,0,255))
                            elif ol: d.text((cx,y0),ch,font=f,fill=(0,0,0,255),stroke_width=K,stroke_fill=(0,0,0,255))
                            if ol: d.text((cx,y0),ch,font=f,fill=(0,0,0,255),stroke_width=K,stroke_fill=(0,0,0,255))
                        else: d.text((cx,y0),ch,font=f,fill=(cols[ci] or col)+(255,))
                        cx+=adv(fn,px,ch)/PP*K
            img.alpha_composite(lay); continue
        if w1<=0 or h1<=0 or o.tex is None: continue
        im=tex(o.tex); m=o.r['SetTextureSliceMargins']; tc=o.r['SetTexCoord']
        if tc and o.wrap:
            n=tc[2]-tc[1]; k=int(im.width*n); q=Image.new('RGBA',(k,im.height)); s0=int((tc[1]%1)*im.width); [q.paste(im,(a-s0,0)) for a in range(0,k+im.width,im.width)]; im=q
        elif tc: im=im.crop((int(tc[1]*im.width),int(tc[3]*im.height),int(tc[2]*im.width),int(tc[4]*im.height)))
        if o.r['SetHorizTile']:
            t=im.resize((im.width*K,im.height*K),Image.LANCZOS); im=Image.new('RGBA',(w1,h1)); [im.paste(t,(a,b)) for a in range(0,w1,t.width) for b in range(0,h1,t.height)]
        elif m:
            l,tp,rr,bt=m[1],m[2],m[3],m[4]; q=min(1,w/(l+rr),h/((tp+bt) or 1e-6)); res=Image.new('RGBA',(w1,h1)); sx=[0,l,im.width-rr,im.width]; sy=[0,tp,im.height-bt,im.height]
            dx=[0,int(l*q*K),w1-int(rr*q*K),w1]; dy=[0,int(tp*q*K),h1-int(bt*q*K),h1]
            for a in range(3):
                for b in range(3):
                    if dx[a+1]>dx[a] and dy[b+1]>dy[b]: 
                        pc=im.crop((sx[a],sy[b],sx[a+1],sy[b+1])); tw,th=dx[a+1]-dx[a],dy[b+1]-dy[b]
                        if o.tiled and (a==1 or b==1):
                            pc=pc.resize((pc.width*K,pc.height*K),Image.LANCZOS); z=Image.new('RGBA',(tw,th)); [z.paste(pc,(e,g)) for e in range(0,tw,pc.width) for g in range(0,th,pc.height)]; pc=z
                        else: pc=pc.resize((tw,th),Image.LANCZOS)
                        res.paste(pc,(dx[a],dy[b]))
            im=res
        else: im=im.resize((w1,h1),Image.LANCZOS)
        if o.r['SetDesaturated'] and o.r['SetDesaturated'][1]:
            a=im.getchannel('A'); im=im.convert('L').convert('RGBA'); im.putalpha(a)
        vc=o.r['SetVertexColor']
        if vc: im=ImageChops.multiply(im,Image.new('RGBA',im.size,tuple(int(255*vc[i]) for i in(1,2,3))+(int(255*(vc[4] or 1)),)))
        if al<1: im.putalpha(im.getchannel('A').point(lambda v:int(v*al)))
        if o.rot: im=im.rotate(math.degrees(o.rot),expand=True,resample=Image.BICUBIC); X=int(X+w1/2-im.width/2); Y=int(Y+h1/2-im.height/2)
        lay=Image.new('RGBA',img.size); lay.paste(im,(X,Y))
        for j in range(1,(len(o.masks) if o.masks else 0)+1):
            mm=o.masks[j]; q=[int(round(v*K)) for v in rect(mm)]; mi=Image.new('L',img.size)
            if q[2]>0 and q[3]>0: mi.paste(tex(mm.tex).getchannel('A').resize((q[2],q[3])),(q[0],q[1]))
            lay.putalpha(ImageChops.multiply(lay.getchannel('A'),mi))
        bm=o.r['SetBlendMode']
        if bm and bm[1]=='ADD':
            a=lay.getchannel('A'); add=Image.composite(lay.convert('RGB'),Image.new('RGB',img.size),a) if 0 else ImageChops.multiply(lay.convert('RGB'),Image.merge('RGB',(a,a,a))); img=ImageChops.add(img.convert('RGB'),add).convert('RGBA')
        else: img.alpha_composite(lay)
    img.crop([int(v*K) for v in crop[2]]).convert('RGB').save(out)

import sys
setup="""W.size[0]=30; for i=6,12 do W.bag[0][i+4]=i end
C_Item.GetItemNameByID=function(id) return ({"Earthstrike","Diamond Flask","Highborne Relic","Slayer's Crest","Badge of the Swarmguard","Blackhand's Breadth"})[id] or "Trinket "..id end
Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(1) TrinketHelperCharDB.sets[1]={[13]=3,[14]=4} TrinketHelperCharDB.sets[2]={[13]=1,[14]=2} TrinketHelperCharDB.sets[4]={[13]=5,[14]=6} """
rank='TrinketHelperCharDB.rank={1,2,3,4,5,6} TrinketHelperCharDB.keep={[1]=20,[2]=60,[3]=15} TrinketHelperCharDB.ranked=true '
if __name__=='__main__':
    names=sys.argv[1:]; ims=[]
    for st in names:
        S=lambda code,out,at:scene(f"TrinketHelperDB={{style='{st}'}} "+setup+code,out,at)
        S(rank+' Run(6)',f'/tmp/v1_{st}.png',(40,60,(0,0,388,400)))
        S(rank+' Run(1) W.cd[1]={W.time,60} Fire("BAG_UPDATE_COOLDOWN") Run(25) Combat(true) W.shift=true ClickB(TrinketDeckSpot5,"LeftButton") W.shift=false Run(6)',f'/tmp/v2_{st}.png',(40,60,(0,0,388,400)))
        S(rank+' TrinketHelperCharDB.stealthSet=1 ClickB(TrinketDeckFrame.gear,"LeftButton") Run(6)',f'/tmp/v3_{st}.png',(40,60,(350,40,670,460)))
        a=[Image.open(f'/tmp/v{i}_{st}.png') for i in(1,2,3)]; o=Image.new('RGB',(sum(x.width for x in a),max(x.height for x in a)),(150,88,74)); x0=0
        for x in a: o.paste(x,(x0,0)); x0+=x.width
        ims.append(o)
    o=Image.new('RGB',(ims[0].width,sum(i.height for i in ims))); y=0
    for i in ims: o.paste(i,(0,y)); y+=i.height
    o.save('/tmp/v_'+names[0]+'.png'); print(o.size)
