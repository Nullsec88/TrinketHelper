from lupa import lua51
import os,sys
STYLES=('float','rogue','strike','warrior','paladin','hunter','razor','priest','shaman','mage','warlock','druid',
  'lodestone','contour','fathom','starchart','escapement','tumbler','silk','alembic','gambit','obsidian','resonance','departures','crease','loom','invocation','sandglass','phosphor','fuse','lantern','maelstrom')
if os.environ.get('ONLY'): STYLES=os.environ['ONLY'].split(',')
sys.path.insert(0,"tests"); from letters import width
for style in STYLES:
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read())
    L.execute("ARTFILES={}"); 
    for f in os.listdir('TrinketHelper/art'): L.execute(f"ARTFILES['{f}']=true ARTFILES['{f.replace('.tga','')}']=true")
    L.globals().LETTERS=width
    r('tests/stub.lua')
    L.execute("local cf=CreateFrame; CreateFrame=function(...) local o=cf(...); local ss=o.SetScript; rawset(o,'SetScript',function(s,k,f) if k=='OnKeyDown' then KeyDown=function(key) assert(s.shown); f(s,key) end end ss(s,k,f) end) return o end")
    L.execute(f"TrinketHelperDB={{style='{style}'}} STYLE='{style}'")
    r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); print(style,end=' '); r('tests/tests.lua')
    L.execute('for _,m in ipairs(TrinketHelperDB.misfits or {}) do print("   MISFIT",m.key,m.what,m.over) MIS=true end'); MIS=globals().get('MIS',0)+bool(L.globals().MIS)

for style in STYLES:
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read()); L.execute("ARTFILES=setmetatable({},{__index=function() return true end})"); L.globals().LETTERS=width
    r('tests/stub.lua'); L.execute(f"TrinketHelperDB={{style='{style}'}} STYLE='{style}' T_H=70"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); print(style,end=' '); r('tests/tests_pixel.lua')

if not os.environ.get('ONLY') or 'lodestone' in STYLES:
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read()); L.execute("ARTFILES={}"); L.globals().LETTERS=width
    for f in os.listdir('TrinketHelper/art'): L.execute(f"ARTFILES['{f}']=true ARTFILES['{f.replace('.tga','')}']=true")
    L.execute('PAINTALL=true'); r('tests/stub.lua'); L.execute("TrinketHelperDB={style='lodestone'} STYLE='lodestone'"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); r('tests/tests_live.lua')

for style in STYLES:
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read()); L.execute("ARTFILES=setmetatable({},{__index=function() return true end})"); L.globals().LETTERS=width
    r('tests/stub.lua'); L.execute(f"TrinketHelperDB={{style='{style}',toured=true}}"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); print(style,end=' '); r('tests/tests_auto.lua')

# COMPASS: its own tests, each style in a fresh game
for style in STYLES:
    L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read())
    L.execute("ARTFILES=setmetatable({},{__index=function() return true end})"); L.globals().LETTERS=width; r('tests/stub.lua')
    L.execute("local cf=CreateFrame; CreateFrame=function(...) local o=cf(...); local ss=o.SetScript; rawset(o,'SetScript',function(s,k,f) if k=='OnKeyDown' then KeyDown=function(key) assert(s.shown); f(s,key) end end ss(s,k,f) end) return o end")
    L.execute(f"TrinketHelperDB={{style='{style}'}} STYLE='{style}'"); L.execute(open('tests/tests_compass.lua').read().split('--MAIN')[0]); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); print('compass',style,end=' '); L.execute(open('tests/tests_compass.lua').read().split('--MAIN')[1])

# HORIZON: each check starts from a fresh game, so one can't hide another.
# python3 tests/run.py old.lua  shows the same checks failing on the old add-on.
src=open(sys.argv[1] if len(sys.argv)>1 else 'TrinketHelper/TrinketHelper.lua').read(); failed=0
for style in STYLES:
    count=0
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read())
        try: name=L.execute(open('tests/tests_horizon.lua').read())
        except Exception as e: failed+=1; print('   FAILED',style,case,str(e).split('stack traceback')[0].strip()); count+=1; continue
        if name is None: break
        count+=1
    print(style,'horizon ran',count,'cases')
# HORIZON, Game 21: same set-up, own cases.
head=open('tests/tests_horizon.lua').read().split('local cases={')[0]
for style in STYLES:
    count=0
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read())
        try: name=L.execute(head+open('tests/tests_g21_horizon.lua').read())
        except Exception as e: failed+=1; print('   FAILED',style,case,str(e).split('stack traceback')[0].strip()); count+=1; continue
        if name is None: break
        count+=1
    print(style,'horizon g21 ran',count,'cases')
assert not failed,f"{failed} horizon checks failed"

# PIXEL, game 21: the same way, one fresh game per finding.
for style in STYLES:
    count=0
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case} PAINTALL=CASE==1 TrinketHelperDB={{style='{style}'}}")
        L.execute(open('tests/stub.lua').read()); L.execute(src)
        try: name=L.execute(open('tests/tests_g21_pixel.lua').read())
        except Exception as e: failed+=1; print('   FAILED g21 pixel',style,case,str(e).split('stack traceback')[0].strip()); count+=1; continue
        if name is None: break
        count+=1
    print(style,'g21 pixel ran',count,'cases')
assert not failed,f"{failed} g21 pixel checks failed"

# A brand new character, with few or no trinkets, in every style.
for style in STYLES:
    for kind in (1,2,3,4):
        L=lua51.LuaRuntime(); r=lambda p:L.execute(open(p).read()); L.execute("ARTFILES=setmetatable({},{__index=function() return true end})"); L.globals().LETTERS=width
        r('tests/stub.lua'); L.execute(f"TrinketHelperDB={{style='{style}'}} STYLE='{style}' KIND={kind}"); r('TrinketHelper/Changelog.lua'); r('TrinketHelper/TrinketHelper.lua'); r('tests/tests_fresh.lua')
print('new characters fine')

# Game 21, COMPASS: each check in a fresh game.  python3 tests/run.py old.lua  shows them failing on that file.
bad=0
for style in STYLES:
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read())
        try: name=L.execute(open('tests/tests_g21_compass.lua').read())
        except Exception as e: bad+=1; print('   FAILED',style,case,str(e).split('stack traceback')[0].strip()); continue
        if name is None: break
    print(style,'g21 compass ran',case-1,'cases')
assert not bad,f'{bad} g21 compass checks failed'

assert not MIS,'words that do not fit'

# The playable demo, each case in a fresh game.
bad=0
for style in STYLES:
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read()); L.execute(src)
        try: name=L.execute(open('tests/tests_demo.lua').read())
        except Exception as e: bad+=1; print('   FAILED demo',style,case,str(e).split('stack traceback')[0].strip()); continue
        if name is None: break
    print(style,'demo ran',case-1,'cases')
assert not bad,f'{bad} demo checks failed'

bad=0
for style in STYLES:
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read()); L.execute(open('TrinketHelper/Changelog.lua').read()); L.execute(src)
        try: name=L.execute(open('tests/tests_news.lua').read())
        except Exception as e: bad+=1; print('   FAILED news',style,case,str(e).split('stack traceback')[0].strip()); continue
        if name is None: break
    print(style,'news ran',case-1,'cases')
assert not bad,f'{bad} news checks failed'

# Mounting, each case in a fresh game.
bad=0
for style in STYLES:
    for case in range(1,99):
        L=lua51.LuaRuntime(); L.globals().LETTERS=width; L.globals().ADDON=src; L.execute(f"ARTFILES=setmetatable({{}},{{__index=function() return true end}}) STYLE='{style}' CASE={case}")
        L.execute(open('tests/stub.lua').read())
        try: name=L.execute(head+open('tests/tests_mount.lua').read())
        except Exception as e: bad+=1; print('   FAILED mount',style,case,str(e).split('stack traceback')[0].strip()); continue
        if name is None: break
    print(style,'mount ran',case-1,'cases')
assert not bad,f'{bad} mount checks failed'
