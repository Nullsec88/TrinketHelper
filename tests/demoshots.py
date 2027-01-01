import os; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
import sys; themes=sys.argv[1:]; sys.argv=['x']; sys.path.insert(0,ROOT+'/tests')
from render2 import *
box=(40,290,(0,0,400,600))
go=' TrinketHelperDB.pos={x=0,y=-60} '
S=[('ClickB(TrinketDeckHelp,"LeftButton") Run(1)'),
('ClickB(TrinketDeckHelp,"LeftButton") PlayAll() for i=1,900 do Run(.1) if TrinketDeckTour.at==2 then break end end Run(1.6)'),
('ClickB(TrinketDeckHelp,"LeftButton") PlayAll() for i=1,35 do if TrinketDeckTour.at==17 then break end ClickB(TrinketDeckTour.next,"LeftButton") Run(.2) end Run(3) for _,b in ipairs{TrinketDeckTop,TrinketDeckBottom} do ClickB(b,"LeftButton") end Run(.5)'),
('ClickB(TrinketDeckHelp,"LeftButton") PlayAll() for i=1,36 do ClickB(TrinketDeckTour.next,"LeftButton") end Run(1)')]
for t in themes:
    im=[]
    for i,c in enumerate(S):
        f=f'/tmp/dm_{t}{i}.png'; scene(f"TrinketHelperDB={{style='{t}'}} "+setup+c,f,box); im.append(Image.open(f))
    w,h=im[0].size; o=Image.new('RGB',(w*4,h)); [o.paste(x,(k*w,0)) for k,x in enumerate(im)]; o.save(f'/tmp/dm_{t}.png')
