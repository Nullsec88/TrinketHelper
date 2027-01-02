"""Runs the real add-on in a web page, so a look can be played with before it ships.

    cd tools/preview && npm i wasmoon-lua5.1 esbuild lodash && python3 build.py

makes site/: index.html, the add-on's Lua, its fonts, its pictures packed into sheets, and Lua 5.1 itself.
Serve it (python3 -m http.server) or publish the folder as an artifact. For another add-on, change CODE below,
game.lua (what the player has, and which settings to start with) and the buttons in index.html."""
import subprocess
import base64,glob,io,json,os,re,shutil; from PIL import Image
os.chdir(os.path.dirname(os.path.abspath(__file__))); N='../..'; A=N+'/TrinketHelper/art/'; S='site/'; b64=lambda b:base64.b64encode(b).decode()
os.makedirs(S+'art',exist_ok=True); [os.remove(f) for f in glob.glob(S+'art/*')]
CODE=('bridge.lua','game.lua',N+'/TrinketHelper/Themes.lua',N+'/TrinketHelper/Dungeons.lua',N+'/TrinketHelper/Damage.lua')
code=[open(N+'/tests/stub.lua').read().split('-- The game loads the living themes')[0]]+[open(f).read() for f in CODE]+[open(N+'/TrinketHelper/Changelog.lua').read(),open(N+'/TrinketHelper/TrinketHelper.lua').read()]
open(S+'addon.js','w').write('// The add-on itself (Themes.lua, TrinketHelper.lua) and the small pretend game it runs in.\nconst LUA='+json.dumps(code,ensure_ascii=False,indent=0).replace('</','<\\/')+';\nconst WASM="'+b64(open('node_modules/wasmoon-lua5.1/dist/liblua5.1.wasm','rb').read())+'";\n')
open('entry.js','w').write("export { Lua } from 'wasmoon-lua5.1';")
subprocess.run('npx esbuild entry.js --bundle --format=iife --global-name=LuaVM --platform=browser --external:node:* --outfile=site/lua.js --log-level=error',shell=True,check=True); os.remove('entry.js'); shutil.copy('index.html',S+'index.html')
# fonts
from fontTools.ttLib import TTFont
F={}
for f in glob.glob(A+'*.ttf'):
    t=TTFont(f); t.flavor='woff2'; o=io.BytesIO(); t.save(o); F[os.path.basename(f)]=b64(o.getvalue())
open(S+'fonts.js','w').write('const FONTS='+json.dumps(F,indent=0)+';\n')
# pictures
K='lode cont fath star esca tumb silk alem gamb obsi reso depa crea loom invo sand phos fuse lant mael'.split(); groups={}
for f in sorted(glob.glob(A+'*.tga')):
    n=os.path.basename(f)[:-4]; m=re.match(r'F(lode|cont|fath|star|esca|tumb|silk|alem|gamb|obsi|reso|depa|crea|loom|invo|sand|phos|fuse|lant|mael|rogue|[wphdismlu])_',n) or re.match(r'L_(lode|cont|fath|star|esca|tumb|silk|alem|gamb|obsi|reso|depa|crea|loom|invo|sand|phos|fuse|lant|mael)_',n)
    g=m[1] if m else 'x'
    if n in('L_invo_gl','L_crea_bit','L_cont_cut','L_alem_liq','L_lant_flame','L_mael_sp','L_invo_tri'): g='x'
    groups.setdefault(g,[]).append((n,Image.open(f).convert('RGBA')))
for f in sorted(glob.glob('icons/*.png')): groups['x'].append((os.path.basename(f)[:-4],Image.open(f).convert('RGBA')))
M={}; sizes=[]
for gi,(g,ims) in enumerate(sorted(groups.items())):
    ims.sort(key=lambda t:(-t[1].height,-t[1].width)); W=2048 if g=='x' else 1028
    x=y=h=0; place=[]
    for n,im in ims:
        if x+im.width+2>W: x=0; y+=h+2; h=0
        place.append((n,im,x+1,y+1)); x+=im.width+2; h=max(h,im.height)
    H=y+h+2; at=Image.new('RGBA',(W,H))
    for n,im,x,y in place: at.paste(im,(x,y)); M[n]=[gi,x,y,im.width,im.height]
    at.save(S+f'art/{g}.webp',quality=88,method=6,alpha_quality=92); sizes.append([g,W,H,os.path.getsize(S+f'art/{g}.webp')//1024])
open(S+'pictures.js','w').write('const SHEETS='+json.dumps([s[:3] for s in sizes])+',PICS='+json.dumps(M,separators=(',',':'))+';\n'); print(sizes,sum(s[3] for s in sizes),'KB'); print({f:os.path.getsize(S+f)//1024 for f in os.listdir(S)})
