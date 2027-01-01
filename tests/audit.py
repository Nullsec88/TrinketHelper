"""The checks every add-on gets: python3 tests/audit.py   (for a new add-on, change FILES, SAVED and LOOKS)"""
import os,sys; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(ROOT); sys.path.insert(0,'tests')
from lupa import lua51; from letters import width
FILES=['TrinketHelper/Changelog.lua','TrinketHelper/TrinketHelper.lua']   # in .toc order; stub.lua already loads Themes.lua
SAVED="TrinketHelperDB={style='%s',toured=true}"
LOOKS="TrinketHelperThemes.themes"; MOVES='{"icon","over","ready"}'      # what each look plays for a swap, a use, and ready again
bad=0
def game(style,seed=1):
    L=lua51.LuaRuntime(); L.execute("ARTFILES=setmetatable({},{__index=function() return true end}) PAINTALL=true"); L.globals().LETTERS=width; r=lambda p:L.execute(open(p).read())
    r('tests/stub.lua'); L.execute(SAVED%style); L.execute(f'math.randomseed({seed}) for i=3,9 do W.bag[0][i]=i end'); [r(f) for f in FILES]; r('tests/audit.lua'); L.execute('Fire("PLAYER_LOGIN") Fire("PLAYER_ENTERING_WORLD") Run(1)'); return L
def say(where,t):
    global bad
    for v in list(t.values())[:12]: bad+=1; print('  ',where,'|',v)
L=game('hunter'); say('looks',L.eval(f'AUDIT.copies({LOOKS},{MOVES})'))
for k,style in enumerate('float rogue strike hunter mage druid lodestone gambit fuse silk maelstrom lantern'.split()):
    L=game(style,k)
    try: say(style,L.eval('AUDIT.play(120)'))
    except Exception as e: bad+=1; print('  ',style,'| error:',str(e)[:300])
print('audit:',bad,'faults'); sys.exit(bool(bad))
