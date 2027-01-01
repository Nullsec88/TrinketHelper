"""Nothing you click may touch the panel's border: python3 tests/border.py   (ONLY=theme,theme for some)
Measures both trinkets and both padlocks, by the pixel, against the panel's own outline, open and folded."""
import os,sys; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0,'tests')
from lupa import lua51; from PIL import Image; from letters import width
A='TrinketHelper/art/'; GAP=3   # clear pixels between the outline and anything you click: the border itself is about 2
def pic(name): return Image.open(A+str(name).split('\\')[-1].replace('.tga','')+'.tga').convert('RGBA').getchannel('A')
def edge(name,box):   # the outermost solid pixels of a picture, where they land on the screen
    im=pic(name); x0,y0,w,h=box; px=im.load(); q=set()
    for y in range(im.height):
        row=[x for x in range(im.width) if px[x,y]>128]
        if row: q|={(x0+(x+.5)/im.width*w,y0+(y+.5)/im.height*h) for x in (row[0],row[-1])}
    return q
def game(style):
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read()); L.execute("ARTFILES=setmetatable({},{__index=function() return true end}) PAINTALL=true"); L.globals().LETTERS=width; r('tests/stub.lua')
    L.execute(f"TrinketHelperDB={{style='{style}',toured=true}}"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); L.execute('Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(1)'); return L
def under(o):
    while o is not None:
        if o.name=='TrinketDeckMini': return True
        o=o.parent
    return False
bad=n=0; only=[k for k in os.environ.get('ONLY','').split(',') if k]
ALL='warrior paladin hunter razor priest shaman mage warlock druid lodestone contour fathom starchart escapement tumbler silk alembic gambit obsidian resonance departures crease loom invocation sandglass phosphor fuse lantern maelstrom'.split()   # The kit is older art, Strike's trinkets lean over its edge on purpose, and Balance has none
for style in only or ALL:
    L=game(style); G=L.globals()
    for state in ('open','folded'):
        if state=='folded': L.execute('ClickB(TrinketDeckFold,"LeftButton") Run(1)')
        R=lambda o:tuple(G.Rect(o))
        masks=[]; sheet=None   # open: the cut-out its animations stay inside of. folded: the small panel's own picture, corners kept and middle stretched
        for o in G.ALLFRAMES.values():
            t=str(o.tex)
            if len(o.pts) and ('_mt' in t or '_mb' in t) and state=='open' and not under(o): masks.append((pic(t),R(o)))
            if t.endswith('_sheet') and state=='folded' and under(o): sheet=(pic(t),R(o))
        def inside(x,y):
            if sheet:
                im,(a,b,w,h)=sheet; u,v=x-a,y-b
                u=u if u<40 else im.width-(w-u) if u>w-40 else 41; v=v if v<40 else im.height-(h-v) if v>h-40 else 41
                return 0<=u<im.width and 0<=v<im.height and im.getpixel((int(u),int(v)))>200
            for im,(a,b,w,h) in masks:
                u,v=int((x-a)/w*im.width),int((y-b)/h*im.height)
                if not(0<=u<im.width and 0<=v<im.height) or im.getpixel((u,v))<128: return False
            return True
        masks=masks or sheet
        for name in ('Top','Bottom'):
            b=G['TrinketDeck'+name]
            for what,o in (('trinket',b.rim),('padlock',b.lock.art)):
                n+=1; out=[(x,y) for x,y in edge(o.tex,R(o)) if not all(inside(x+dx*GAP,y+dy*GAP) for dx in(-.71,0,.71) for dy in(-.71,0,.71))]
                if out: bad+=1; print(f'   {style} {state}: the {name.lower()} {what} touches the border ({len(out)} points, near {out[0][0]:.0f},{out[0][1]:.0f})')
        if not masks: bad+=1; print('   no outline for',style,state)
print('border:',n,'measured,',bad,'too close'); sys.exit(bool(bad))
