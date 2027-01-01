import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

import sys; sys.path.insert(0,ROOT+'/tests'); sys.argv=['x']
from render2 import *
three='Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); W.worn={[13]=1,[14]=2} for b=0,4 do W.bag[b]={} end W.bag[0][1]=3 Fire("BAG_UPDATE_DELAYED") Run(1) ClickB(TrinketDeckRanked,"LeftButton") Run(8) '
ts=['priest','hunter','paladin','warlock','mage','druid','warrior','razor','shaman','rogue','strike','float']; o=Image.new('RGB',(330*2*6,480*2*2))
for c,t in enumerate(ts):
    fight='Combat(true) Run(2)' if c%2 else ''
    for y,h,code in ((0,325,three+fight),(325,155,three+'ClickB(TrinketDeckFold,"LeftButton") Run(7)')):
        scene(f"TrinketHelperDB={{style='{t}',toured=true}} "+code,'/tmp/o.png',(11,30 if y==0 else 0,(0,0,330,h))); o.paste(Image.open('/tmp/o.png'),(c%6*660,c//6*960+y*2))
o.resize((o.width*6//10,o.height*6//10),Image.LANCZOS).save('/tmp/all.png')
