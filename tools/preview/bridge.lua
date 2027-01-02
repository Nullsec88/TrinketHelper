-- Runs the real add-on in the page: a pretend game underneath it, and a list of what to draw for the page on top.
local floor,char,concat=math.floor,string.char,table.concat
local function two(v) local n=floor(v+.5)+7938 if n<0 then n=0 elseif n>15875 then n=15875 end return floor(n/126)+1,n%126+1 end
local function pos(v) local n=floor(v*64+.5)+1000000 if n<0 then n=0 elseif n>2000375 then n=2000375 end local m=floor(n/126) return floor(m/126)+1,m%126+1,n%126+1 end
local function one(v) if v<0 then v=0 elseif v>1 then v=1 end return floor(v*125)+1 end
local byte1=function(n) return n+1 end
TEXID,TEXNAMES={},{}
local function tid(n) n=tostring(n) local i=TEXID[n] if not i then i=#TEXNAMES+1 TEXNAMES[i]=n TEXID[n]=i TEXNEW=true end return i end
local AT={LEFT={0,.5},RIGHT={1,.5},TOP={.5,0},BOTTOM={.5,1},CENTER={.5,.5},TOPLEFT={0,0},TOPRIGHT={1,0},BOTTOMLEFT={0,1},BOTTOMRIGHT={1,1}}
local cache={}
local slow=Rect
-- The same sums as the pretend game's own, but worked out once a frame.
local function rect(o)
  local c=cache[o] if c then return c[1],c[2],c[3],c[4] end
  if o==UIParent then return 0,0,1600/SCALE,900/SCALE end
  if o==TrinketDeckFrame then c={0,0,o.w,o.h} cache[o]=c return 0,0,o.w,o.h end
  local x0,x1,xm,y0,y1,ym
  for i=1,#o.pts do local p=o.pts[i]
    local pt,rel,rp,ox,oy=p[1],o.parent or UIParent,p[1],0,0
    local n=2 if type(p[2])=="table" then rel=p[2] n=3 end if type(p[n])=="string" then rp=p[n] n=n+1 end ox,oy=p[n] or 0,p[n+1] or 0
    local rx,ry,rw,rh=rect(rel) local a,b=AT[rp],AT[pt]
    local X,Y=rx+rw*a[1]+ox,ry+rh*a[2]-oy
    if b[1]==0 then x0=X elseif b[1]==1 then x1=X else xm=X end
    if b[2]==0 then y0=Y elseif b[2]==1 then y1=Y else ym=Y end
  end
  local w,h=o.w,o.h
  if o.kind=="FontString" then w=w or WidthOf(o) h=h or (o.r.SetFont and o.r.SetFont[2] or 1) end
  w,h=w or 0,h or 0
  local x,y if x0 and x1 then x,w=x0,x1-x0 elseif x0 then x=x0 elseif x1 then x=x1-w elseif xm then x=xm-w/2 else x=0 end
  if y0 and y1 then y,h=y0,y1-y0 elseif y0 then y=y0 elseif y1 then y=y1-h elseif ym then y=ym-h/2 else y=0 end
  cache[o]={x,y,w,h} return x,y,w,h
end
RectNow=rect
local seen,alphas={},{}
local function vis(o) if not o then return true end local v=seen[o] if v==nil then v=o.shown and vis(o.parent) or false seen[o]=v end return v end
local function alpha(o) if not o then return 1 end local a=alphas[o] if not a then a=(o.r.SetAlpha and o.r.SetAlpha[1] or 1)*alpha(o.parent) alphas[o]=a end return a end
local SO={BACKGROUND=0,LOW=1,MEDIUM=2,HIGH=3,DIALOG=4,FULLSCREEN=5,FULLSCREEN_DIALOG=6,TOOLTIP=7}
local LO={BACKGROUND=0,BORDER=1,ARTWORK=2,OVERLAY=3,HIGHLIGHT=4}
local function strata(f) while f do if f.strata then return SO[f.strata] end f=f.parent end return 2 end
local known,order,level=0,{},{}
local function sortkey(o) local p=o.parent or o if o.kind=="Cooldown" then p=o end return strata(p)*1e9+p:GetFrameLevel()*1e6+(o.kind=="Cooldown" and 5e5 or LO[o.layer or "ARTWORK"]*1e5+((o.sub or 0)+8)*1e3)+0 end
local KINDS={Texture=1,Line=1,FontString=1,Cooldown=1}
local resort=0
local function Order()
  resort=resort+1
  if known==#ALLFRAMES and resort%30~=0 then return end
  for i=known+1,#ALLFRAMES do local o=ALLFRAMES[i] if KINDS[o.kind] and o.parent~=Minimap and not (o.parent and o.parent.name=="TrinketDeckMinimapButton") then order[#order+1]=o end end
  known=#ALLFRAMES
  for _,o in ipairs(order) do level[o]=sortkey(o) end
  table.sort(order,function(a,b) local x,y=level[a],level[b] if x~=y then return x<y end return a.idx<b.idx end)
end
local function mask(out,m) local x,y,w,h=rect(m) local a,b,c=pos(x+w/2) local d,e,f=pos(y+h/2) local g,i,j=pos(w) local k,l,q=pos(h) local r1,r2=two((m.rot or 0)%6.28318*1000) local t1,t2=two(tid(m.tex)) out[#out+1]=char(t1,t2,a,b,c,d,e,f,g,i,j,k,l,q,r1,r2) end
function DRAW()
  cache,seen,alphas={},{},{}
  Order()
  local out,words,n={},{},0
  for i=1,#order do local o=order[i]
    if o.layer~="HIGHLIGHT" and vis(o) then
      local a=alpha(o)
      if a>.003 then
        if o.kind=="FontString" then
          if o.text~=nil and o.text~="" and o.r.SetFont then local x,y,w,h=rect(o) local c,f,s=o.r.SetTextColor or {1,.82,0},o.r.SetFont,o.r.SetShadowColor
            words[#words+1]=concat({tostring(o.text),f[1]:match("art\\(.+)$") or "C_Text.ttf",("%.2f"):format(f[2]),f[3] or "",("%.2f\t%.2f\t%.2f\t%.2f"):format(x,y,w,h),o.r.SetJustifyH and o.r.SetJustifyH[1] or "CENTER",("%.3f\t%.3f\t%.3f\t%.2f"):format(c[1],c[2],c[3],a),o.wraps and 1 or 0,(not s or s[4]==nil or s[4]>0) and 1 or 0},"\t") end
        elseif o.kind=="Line" then
          local p,q=o.from,o.to local rx,ry,rw,rh=rect(p[2]) local c=AT[p[1]] local x1,y1=rx+rw*c[1]+p[3],ry+rh*c[2]-p[4]
          rx,ry,rw,rh=rect(q[2]) c=AT[q[1]] local x2,y2=rx+rw*c[1]+q[3],ry+rh*c[2]-q[4]
          local v=o.r.SetVertexColor or {1,1,1} local bm=o.r.SetBlendMode
          local A,B,C=pos(x1) local D,E,F=pos(y1) local G,I,J=pos(x2) local K,L,M=pos(y2)
          n=n+1 out[#out+1]=char(2,A,B,C,D,E,F,G,I,J,K,L,M,one(o.thick/8),one(v[1]),one(v[2]),one(v[3]),one(a),bm and bm[1]=="ADD" and 2 or 1)
        elseif o.kind=="Cooldown" then
          local len=o.cdlen or 0 local f=len>0 and (W.time-o.cdstart)/len or 2
          if f>=0 and f<1 then local x,y,w,h=rect(o) local s=o.r.SetSwipeColor or {0,0,0,.8}
            if o.swipe and not o.noswipe and w>0 then local A,B,C=pos(x+w/2) local D,E,F=pos(y+h/2) local G,I,J=pos(w) local K,L,M=pos(h) local t1,t2=two(tid(o.swipe)) local f1,f2=two(f*10000-5000)
              n=n+1 out[#out+1]=char(4,t1,t2,A,B,C,D,E,F,G,I,J,K,L,M,one(s[1]),one(s[2]),one(s[3]),one((s[4] or 1)*a),f1,f2,o.r.SetReverse and o.r.SetReverse[1] and 2 or 1) end
            if o.countfont and not (o.r.SetHideCountdownNumbers and o.r.SetHideCountdownNumbers[1]) then local F=_G[o.countfont].r.SetFont local left=math.ceil(len*(1-f)) words[#words+1]=concat({left>=60 and math.ceil(left/60).."m" or tostring(left),F[1]:match("art\\(.+)$"),("%.2f"):format(F[2]),"OUTLINE",("%.2f\t%.2f\t%.2f\t%.2f"):format(x,y,w,h),"CENTER",("1\t1\t1\t%.2f"):format(a),0,0},"\t") end
          end
        elseif o.tex then local x,y,w,h=rect(o)
          if w>0 and h>0 then
            local v,tc,bm,ms=o.r.SetVertexColor,o.r.SetTexCoord,o.r.SetBlendMode,o.masks
            local sl=o.r.SetTextureSliceMargins
            local A,B,C=pos(x+w/2) local D,E,F=pos(y+h/2) local G,I,J=pos(w) local K,L,M=pos(h) local t1,t2=two(tid(o.tex)) local r1,r2=two((o.rot or 0)%6.28318*1000)
            local u1,u2=two((tc and tc[1] or 0)*1500) local u3,u4=two((tc and tc[2] or 1)*1500) local u5,u6=two((tc and tc[3] or 0)*1500) local u7,u8=two((tc and tc[4] or 1)*1500)
            local flags=(bm and bm[1]=="ADD" and 1 or 0)+(o.r.SetDesaturated and o.r.SetDesaturated[1] and 2 or 0)+(o.wrap and 4 or 0)+(o.tiled and 8 or 0)+(o.r.SetHorizTile and 16 or 0)
            local nm=ms and #ms or 0 if nm>3 then nm=3 end
            n=n+1 out[#out+1]=char(1,t1,t2,A,B,C,D,E,F,G,I,J,K,L,M,r1,r2,one(v and v[1] or 1),one(v and v[2] or 1),one(v and v[3] or 1),one(a*(v and v[4] or 1)),u1,u2,u3,u4,u5,u6,u7,u8,flags+1,sl and 2 or 1,byte1(sl and sl[1] or 0),byte1(sl and sl[2] or 0),byte1(sl and sl[3] or 0),byte1(sl and sl[4] or 0),nm+1)
            for k=1,nm do mask(out,ms[k]) end
          end
        end
      end
    end
  end
  if TEXNEW then TEXNEW=nil NEWTEX(concat(TEXNAMES,"\n")) end
  SHOW(concat(out),concat(words,"\n"))
end
-- The game's clock.
local ticking,tickat={},0
function STEP(dt)
  W.time=W.time+dt
  local due for i=#W.timers,1,-1 do if W.timers[i].t<=W.time+1e-6 then due=due or {} table.insert(due,1,table.remove(W.timers,i)) end end
  if due then for _,x in ipairs(due) do x.f() end end
  if tickat~=#ALLFRAMES then for i=tickat+1,#ALLFRAMES do local f=ALLFRAMES[i] if f.kind=="Frame" or f.kind=="Button" then ticking[#ticking+1]=f end end tickat=#ALLFRAMES end
  for i=1,#ticking do local f=ticking[i] local u=f.scripts.OnUpdate if u and f.shown then u(f,dt) end end
end
-- What's under the pointer.
local function inside(o,x,y) local l,t,w,h=rect(o) return x>=l and y>=t and x<l+w and y<t+h end
function HIT(x,y) local best,key cache,seen={},{}
  for i=1,#ALLFRAMES do local o=ALLFRAMES[i] if o.kind=="Button" and o.parent~=Minimap and vis(o) and #o.pts>0 and inside(o,x,y) then local k=strata(o)*1e6+o:GetFrameLevel()*1e3+i/1e4 if not key or k>key then best,key=o,k end end end
  return best end
local over
local function call(o,name) for _,f in ipairs(o.hooks[name] or {}) do f(o) end if o.scripts[name] then o.scripts[name](o) end end
function MOVE(x,y) W.mx,W.my=x,y local o=HIT(x,y) if o~=over then if over then W.over=nil call(over,"OnLeave") TIPHIDE() end over=o W.over=o if o then TIPHIDE() call(o,"OnEnter") end end return o~=nil end
function LEAVE() if over then W.over=nil call(over,"OnLeave") over=nil TIPHIDE() end end
function CLICK(x,y,button,shift) local o=HIT(x,y) if not o then return end W.shift=shift or nil
  if o==TrinketDeckTop or o==TrinketDeckBottom then if button=="LeftButton" then USE(o==TrinketDeckTop and 13 or 14) else ClickB(o,button) end
  else if o.scripts.OnMouseDown then o.scripts.OnMouseDown(o) end ClickB(o,button) if o.scripts.OnMouseUp then o.scripts.OnMouseUp(o) end end
  W.shift=nil return true end
function USE(slot) local id=W.worn[slot] local c=id and W.cd[id] if not id then return end if c and c[1]+c[2]>W.time then W.cd[id]=nil Fire("BAG_UPDATE_COOLDOWN") At(.3,function() if W.worn[slot]==id then USE(slot) end end) return end UseT(slot,40) AGAIN=slot end
function AGAINREADY() for id,c in pairs(W.cd) do c[1]=W.time-c[2]+1.2 end Fire("BAG_UPDATE_COOLDOWN") end
local turn=0
function SWAP() turn=turn+1 local t={} for i=1,36 do local s=_G["TrinketDeckSpot"..i] if s and s.shown and s.id and s.id~=W.worn[13] and s.id~=W.worn[14] then t[#t+1]=s end end if #t==0 then return end W.shift=turn%2==0 or nil ClickB(t[turn*2%#t+1],"LeftButton") W.shift=nil end
function FOLD(on) if (TrinketHelperDB.mini==true)~=on then ClickB(TrinketDeckFold,"LeftButton") TIPHIDE() end end
function THEME(key) for i=1,40 do local b=_G["TrinketDeckStyle"..i] if b and b.style==key then ClickB(b,"LeftButton") end end end
function THEMES() local t={} for i=1,40 do local b=_G["TrinketDeckStyle"..i] if b then t[#t+1]=b.style.."\t"..b.label.text end end return concat(t,"\n") end
function VIEW() local x0,y0,x1,y1=0,0,308,276 cache={} for _,n in ipairs{"TrinketDeckOptions","TrinketDeckRanks","TrinketDeckCard","TrinketDeckTour","TrinketHelperWhatsNew","TrinketHelperLink","TrinketHelperTip","TrinketHelperFoes"} do local o=_G[n] if o and vis(o) then local x,y,w,h=rect(o) if x<x0 then x0=x end if y<y0 then y0=y end if x+w>x1 then x1=x+w end if y+h>y1 then y1=y+h end end end local b=TrinketDeckFrame:GetHeight() BOX(x0,y0,x1,y1) end
