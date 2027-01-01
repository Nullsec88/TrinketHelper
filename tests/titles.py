import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys; sys.path.insert(0,ROOT+'/tests'); sys.argv=['x']
from render2 import *
ts=['priest','paladin','hunter','rogue','strike','float']; o=Image.new('RGB',(330*2*3,150*2*2))
for c,t in enumerate(ts):
    scene(f"TrinketHelperDB={{style='{t}',toured=true}} "+'Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Run(7) for i=1,300 do Run(.05) if TrinketDeckFrame.title.line.r.SetAlpha[1]>.93 then break end end','/tmp/o.png',(11,10,(0,0,330,150))); o.paste(Image.open('/tmp/o.png'),(c%3*660,c//3*300))
o.save('/tmp/titles.png')
