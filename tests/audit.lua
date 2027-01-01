-- Checks that suit any add-on. Load after the pretend game (stub.lua) and the add-on. Each call gives a list of faults.
AUDIT={}
local function name(o) local t={} while o do local n=rawget(o,"name") t[#t+1]=type(n)=="string" and n or o.kind o=o.parent end return table.concat(t," < ",1,math.min(3,#t)) end
local function shown(o) while o do if not o.shown then return false end o=o.parent end return true end
local function alpha(o) return o.r.SetAlpha and o.r.SetAlpha[1] or 1 end
-- Anything still drawn although what it's pinned to is hidden: glows left on folded-away buttons, rings round a closed window.
function AUDIT.ghosts() local bad={}
  for _,o in ipairs(ALLFRAMES) do if (o.kind=="Texture" or o.kind=="Line" or o.kind=="FontString") and shown(o) and alpha(o)>0 and (o.kind~="FontString" or o.text and o.text~="") then
    for _,p in ipairs(o.kind=="Line" and {o.from,o.to} or o.pts) do local to=p and p[2] if type(to)=="table" and (to.kind=="Frame" or to.kind=="Button") and not shown(to) then bad[#bad+1]=name(o).." ("..tostring(o.tex or o.text)..") is pinned to hidden "..name(to) break end end end end
  return bad end
-- Buttons you could click but can't see.
function AUDIT.unseen() local bad={}
  for _,o in ipairs(ALLFRAMES) do if o.kind=="Button" and shown(o) then local a,q=1,o while q do a=a*alpha(q) q=q.parent end if a<=0 then bad[#bad+1]=name(o).." is there but can't be seen" end end end
  return bad end
-- Two looks that share a move. looks = { name = { swap = f, use = f } }: the same function twice is a fault.
function AUDIT.copies(looks,moves) local bad={}
  for _,m in ipairs(moves) do local who={} for look,t in pairs(looks) do local f=t[m] if f then if who[f] then bad[#bad+1]=look.." and "..who[f].." play the same "..m end who[f]=look else bad[#bad+1]=look.." has no "..m.." of its own" end end end
  return bad end
-- Clicks every visible button at random, lets time pass, and runs the checks after each. Errors stop it.
function AUDIT.play(steps,skip) local bad,seen={},{}
  for n=1,steps do local t={} for _,o in ipairs(ALLFRAMES) do if o.kind=="Button" and shown(o) and not (skip and skip(o)) then t[#t+1]=o end end
    local b=t[math.random(math.max(1,#t))] if b then Hover(b) ClickB(b,math.random(4)==1 and "RightButton" or "LeftButton") end Run(math.random()*1.2)
    local early={} for _,f in ipairs(AUDIT.ghosts()) do early[f]=true if not seen[f] then seen[f]=true bad[#bad+1]=f.."  [after "..(b and name(b) or "nothing").."]" end end Run(.6) -- a window may still be fading in
    for _,check in ipairs{AUDIT.ghosts,AUDIT.unseen} do for _,f in ipairs(check()) do if not seen[f] then seen[f]=true bad[#bad+1]=f.."  [after "..(b and name(b) or "nothing").."]" end end end end
  return bad end
