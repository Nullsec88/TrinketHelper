-- Trinket Helper: a trinket manager for World of Warcraft: Forever.
-- Trinkets cannot be changed in combat. A pick made in combat waits, then goes
-- on as soon as combat drops (Vanish, Feign Death, or the end of the fight).

local TOP, BOTTOM = 13, 14
local SLOT_NAME = { [TOP] = "top", [BOTTOM] = "bottom" }
local MAX_SPOTS, COLS = 36, 6
local SET_NAMES = { "Opener", "Fight", "Escape", "Travel", "Raid" } -- and a sixth, if you add one
local ART = "Interface\\AddOns\\TrinketHelper\\art\\"
local EMPTY = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
-- Filled in by the chosen style.
local GOLD, TEAL, GREY, IVORY = { 1, 1, 1 }, { 1, 1, 1 }, { 1, 1, 1 }, { 1, 1, 1 }

local db, char
local queue = {}            -- [slot] = item id waiting to go on
local auto = {}             -- [slot] = true when a rule, not a click, lined it up
local hold = {}             -- [slot] = {id, start}: hand-picked while ranked is on
local cooldowns = {}        -- [id] = {start, duration}, last known
local rankRetryAt = 0
local MAX_RANKS = 10
-- Putting on a usable trinket locks it for 30 seconds anyway, so one with this
-- little time left loses nothing by going on now.
local EQUIP_LOCK = 31
local tries, worker = 0, nil
local gathering, gatherSteps = false, 0
-- During the demo, sim stands in for your bags, worn slots and cooldowns, and
-- char is a throwaway copy. Nothing in here ever reaches the real ones.
local sim
local wasStealthed = false
local bags, order = {}, {}  -- bags[id] = {bag, slot, link, icon, bound}
local main, case, bench, options, ranks, rankButton, status, keyCatcher
local equipped, spots, setButtons = {}, {}, {}
local hovered, binding = nil, false
local layoutPending, keysPending, shownPending = false, false, false
local Make = {}             -- everything that builds the windows
local ApplyStyle, stylePending, EndPractice, SetPanelShown, SetBinding, StartPractice
local Refresh, Process, ApplyLayout, ApplyKeys, RefreshOptions, StartWorker, RankStep, RefreshRanks
local Ease = {}             -- helpers for help, settings, profiles and the demo
-- Where the padlock sits when its usual corner won't do: under a pointed or round top,
-- or beside a square trinket, so it never lies on a frame or on the panel's border.
Ease.LockSpot = { w = { "BOTTOMLEFT", -8, -5 }, l = { "BOTTOMLEFT", -8, -5 }, u = { "BOTTOMLEFT", -8, -5 }, mael = { "TOPLEFT", -22, -29 } }
Ease.LockSpot.tumb = { "TOPLEFT", -22, -3 }
for _, letter in ipairs({ "cont", "loom", "crea", "depa", "phos", "lant" }) do Ease.LockSpot[letter] = { "TOPLEFT", -20, -11 } end

local HZ = {}               -- helpers for putting trinkets on
local Pixel = {} -- helpers for drawing and motion

---------------------------------------------------------------- helpers

local function Say(text, color)
    if not status then return end
    color = color or GREY
    status:SetText(text)
    status:SetTextColor(color[1], color[2], color[3])
    status.untilTime = GetTime() + 5
end

local function Click(on)
    if db.sound then
        PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    end
end

local function InFight()
    return InCombatLockdown() or UnitAffectingCombat("player") or sim ~= nil and sim.fight
end

local function Worn(slot)
    if sim then return sim.worn[slot] end
    return GetInventoryItemID("player", slot)
end
local function Other(slot) return slot == TOP and BOTTOM or TOP end

local function ItemName(id)
    return id and (C_Item.GetItemNameByID(id) or sim and sim.names[id] or ("item " .. id)) or "nothing"
end

local function ItemIcon(id)
    return id and select(5, C_Item.GetItemInfoInstant(id)) or EMPTY
end

local function IsTrinket(id)
    return id and select(4, C_Item.GetItemInfoInstant(id)) == "INVTYPE_TRINKET"
end

local function Owned(id)
    return id and (bags[id] or Worn(TOP) == id or Worn(BOTTOM) == id) and true or false
end

---------------------------------------------------------------- bags

local function Scan()
    wipe(bags)
    local known = {}
    for _, id in ipairs(char.order) do known[id] = true end
    local function Learn(id)
        if not known[id] then
            known[id] = true
            table.insert(char.order, id)
        end
    end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = Worn(slot)
        if id then Learn(id) end
    end
    if sim then
        for i, id in ipairs(sim.bag) do Learn(id); bags[id] = { sim = i } end
    end
    for bag = 0, sim and -1 or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and IsTrinket(info.itemID) then
                Learn(info.itemID)
                -- Of two the same, keep the one that still has to move.
                local twin = bags[info.itemID]
                bags[info.itemID] = twin and char.bag and twin.bag ~= char.bag and twin or { bag = bag, slot = slot, link = info.hyperlink,
                    icon = info.iconFileID, bound = info.isBound, locked = info.isLocked }
            end
        end
    end
    wipe(order)
    for _, id in ipairs(char.order) do
        if Owned(id) then table.insert(order, id) end
    end
    Ease.FollowKeys()
end

-- a key belongs to a trinket, not to a place in the row. When the
-- row shifts (a trinket banked, or dragged elsewhere) its key moves with it.
function Ease.FollowKeys()
    if not char.keyItem or not next(char.keyItem) or binding or InCombatLockdown() then return end
    local place, changed = {}, false
    for i = 1, math.min(#order, MAX_SPOTS) do place[order[i]] = "TrinketDeckSpot" .. i end
    for key, id in pairs(char.keyItem) do
        if char.keys[key] ~= place[id] then char.keys[key], changed = place[id], true end
    end
    if changed then ApplyKeys() end
end

-- keys set before this version pointed at a place. Give them to
-- whatever sits there now.
function Ease.AdoptKeys()
    for key, name in pairs(char.keys) do
        local id = order[tonumber(name:match("^TrinketDeckSpot(%d+)$")) or 0]
        if id and not char.keyItem[key] then char.keyItem[key] = id end
    end
end

-- names of keys, short enough for the corner of a tile.
Ease.KEYS = { PAGEUP = "PU", PAGEDOWN = "PD", HOME = "Hm", END = "En", INSERT = "In", DELETE = "De", SPACE = "Sp",
    BACKSPACE = "Bk", TAB = "Tb", CAPSLOCK = "Cp", ENTER = "Et", PRINTSCREEN = "Ps", SCROLLLOCK = "Sl", PAUSE = "Pa",
    NUMLOCK = "Nl", UP = "Up", DOWN = "Dn", LEFT = "Lt", RIGHT = "Rt", NUMPADPLUS = "N+", NUMPADMINUS = "N-",
    NUMPADMULTIPLY = "N*", NUMPADDIVIDE = "N/", NUMPADDECIMAL = "N.", NUMPADENTER = "NE" }
function Ease.ShortKey(key)
    local mods, base = "", key
    for word, letter in pairs({ ["CTRL-"] = "c", ["SHIFT-"] = "s", ["ALT-"] = "a" }) do
        local at, to = base:find(word, 1, true)
        if at and to < #base then base, mods = base:sub(1, at - 1) .. base:sub(to + 1), mods .. letter end
    end
    return Ease.KEYS[base] and mods .. Ease.KEYS[base] or nil
end

-- a spare's key stays inside its tile and off its rank number.
function Ease.FitKey(b)
    local f, words = b.key, b.key:GetText() or ""
    local ranked = (b.rank:GetText() or "") ~= ""
    local state = words .. "/" .. tostring(ranked) .. "/" .. db.style
    if b.keyState == state then return end
    b.keyState = state
    local size = f.size
    f:SetFont(f.file, size, f.flags)
    while size > 8 and f:GetUnboundedStringWidth() > b.w - 5 do
        size = size - 1
        f:SetFont(f.file, size, f.flags)
    end
    f:ClearAllPoints()
    f:SetPoint(ranked and "BOTTOMRIGHT" or "TOPRIGHT", -2, ranked and 2 or -1)
end

-- Spare trinkets can all live in one bag. Moves one item per step.
local function GatherStep()
    if sim or not char.bag then return false end
    if GetCursorInfo() or SpellIsTargeting and SpellIsTargeting() then return true end
    gatherSteps = gatherSteps + 1
    if gatherSteps > 40 then return false end
    for _, home in pairs(bags) do
        if home.bag ~= char.bag then
            if home.locked then return true end
            local free, family = C_Container.GetContainerNumFreeSlots(char.bag)
            local list = C_Container.GetContainerFreeSlots(char.bag)
            if not free or free == 0 or (family and family ~= 0) or not list or #list == 0 then
                Say("Your trinket bag is full.", GOLD)
                return false
            end
            C_Container.PickupContainerItem(home.bag, home.slot)
            C_Container.PickupContainerItem(char.bag, list[#list])
            return true
        end
    end
    return false
end

---------------------------------------------------------------- swapping

-- what this add-on asked for lately, so a trinket put on any other
-- way (from the bags or the character window) can be told apart.
HZ.sent, HZ.lastWorn, HZ.readAt = {}, {}, {}
function HZ.Sent(slot, id) HZ.sent[slot] = { id, GetTime() } end

-- nothing can be put on in the middle of a cast.
function HZ.Casting()
    if sim then return false end
    if SpellIsTargeting and SpellIsTargeting() then return true end -- a poison or Disenchant would hit the trinket
    for _, info in ipairs({ UnitCastingInfo or false, UnitChannelInfo or false }) do
        local name = info and info("player")
        if issecretvalue and issecretvalue(name) then return false end
        if name then return true end
    end
    return false
end

-- on a vanilla client a feigning hunter counts as dead, which kept a
-- Feign Death swap from ever going on.
function HZ.Dead()
    if not UnitIsDeadOrGhost("player") then return false end
    if UnitIsGhost and UnitIsGhost("player") then return true end
    if UnitIsFeignDeath and UnitIsFeignDeath("player") then return false end
    local auras = C_UnitAuras
    return not (auras and auras.GetPlayerAuraBySpellID and auras.GetPlayerAuraBySpellID(5384))
end

-- On a mount, with a profile chosen for it. Flying with a flight master isn't riding.
function HZ.Mounted()
    if sim then return sim.riding == true end -- the demo's pretend mount
    return HZ.OnMount()
end
function HZ.OnMount()
    return IsMounted and IsMounted() and not (UnitOnTaxi and UnitOnTaxi("player")) or false
end
function HZ.Riding()
    return char.mountSet and char.sets[char.mountSet] and HZ.Mounted() or false
end

-- a trinket the game refuses twice in a row (level, class, only one like it
-- allowed) sits out for 5 seconds, then 10, 20 and so on, so the next in the ranking gets on.
HZ.fails, HZ.rest = {}, {}
function HZ.Refused()
    for slot, id in pairs(queue) do
        if auto[slot] then
            local n = (HZ.fails[id] or 0) + 1
            HZ.fails[id] = n
            if n > 1 then HZ.rest[id] = GetTime() + math.min(600, 5 * 2 ^ (n - 2)) end
        end
    end
end
function HZ.Resting(id) return not sim and (HZ.rest[id] or 0) > GetTime() end

-- a trinket that binds when worn asks first. Ask once, wait for the answer,
-- and take No for an answer. True while the question is open.
function HZ.Asking()
    local ask = HZ.ask
    if not ask or queue[ask.slot] ~= ask.id or not StaticPopup_Visible then return false end
    if StaticPopup_Visible("EQUIP_BIND") or StaticPopup_Visible("EQUIP_BIND_TRADEABLE") or StaticPopup_Visible("EQUIP_BIND_REFUNDABLE") then
        ask.seen = GetTime()
        Say("Click Okay on the popup to put it on.", GOLD)
        return true
    end
    if not ask.seen then return false end
    if GetTime() - ask.seen < 1.5 then return true end -- you may have said yes
    HZ.ask, HZ.rest[ask.id] = nil, GetTime() + 600
    queue[ask.slot], auto[ask.slot], tries = nil, nil, 0
    Say(ItemName(ask.id) .. " stays in your bags.")
    return true
end

local function HasQueue() return queue[TOP] ~= nil or queue[BOTTOM] ~= nil end

local function ClearSlot(slot)
    queue[slot], auto[slot] = nil, nil
    if HZ.ask and HZ.ask.slot == slot then HZ.ask = nil end -- answered or called off
end
local function ClearQueue() wipe(queue); wipe(auto); HZ.ask = nil end
local function HasManual()
    return (queue[TOP] and not auto[TOP]) or (queue[BOTTOM] and not auto[BOTTOM]) or false
end

local function FinishSlot(slot)
    local id = queue[slot]
    ClearSlot(slot)
    HZ.fails[id], HZ.rest[id] = nil, nil
    tries = 0
    Say(ItemName(id) .. " is on (" .. SLOT_NAME[slot] .. ").", TEAL)
    if char.bag then gathering, gatherSteps = true, 0 end
end

Process = function()
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and Worn(slot) == queue[slot] then FinishSlot(slot) end
    end
    if not HasQueue() or InFight() or not sim and HZ.Dead() then return end
    if HZ.Casting() then return end -- wait, and don't count it as a failed try

    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and not Owned(queue[slot]) then
            Say(ItemName(queue[slot]) .. " isn't in your bags.", GOLD)
            ClearSlot(slot)
        end
    end

    if sim then return sim.PutOn() end
    if HZ.Asking() then return end

    -- Trading places between the two worn slots comes first and goes alone.
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = queue[slot]
        if id and not bags[id] then
            if GetCursorInfo() or IsInventoryItemLocked(TOP) or IsInventoryItemLocked(BOTTOM) then return end
            tries = tries + 1
            HZ.Sent(slot, id)
            HZ.Sent(Other(slot), Worn(slot))
            PickupInventoryItem(Other(slot))
            PickupInventoryItem(slot)
            return
        end
    end
    -- If one of these picks is about to be replaced, its bag spot changes, so
    -- both can go in the same moment only because both start in the bags.
    local sent = false
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local home = queue[slot] and bags[queue[slot]]
        if home and not home.locked and not IsInventoryItemLocked(slot) then
            HZ.Sent(slot, queue[slot])
            C_Item.EquipItemByName(home.link, slot)
            home.locked = true
            sent = true
            if home.bound == false then -- one question at a time
                HZ.ask = { slot = slot, id = queue[slot] }
                break
            end
        end
    end
    if sent then tries = tries + 1 end
end

StartWorker = function()
    if worker then return end
    worker = C_Timer.NewTicker(0.25, function()
        Scan()
        if HasQueue() then
            Process()
            if tries >= 16 then
                Say(char.ranked and not HasManual() and "That swap was blocked. Trying again soon."
                    or "The game wouldn't let me put that on.", GOLD)
                HZ.Refused()
                ClearQueue()
                tries = 0
                rankRetryAt = GetTime() + 5
            end
        elseif gathering then
            gathering = GatherStep()
        end
        if (not HasQueue() or InFight()) and not gathering then
            worker:Cancel()
            worker = nil
        end
        Refresh()
    end)
end

local function Go()
    Scan()
    Process()
    if HasQueue() and not InFight() or gathering then StartWorker() end
    Refresh()
end

---------------------------------------------------------------- ranked swap

-- Start time and seconds left. Falls back to the last known timing if the game
-- is hiding timings from add-ons at the moment.
local function CooldownOf(id)
    local home, start, duration = bags[id], nil, nil
    if sim then
        local cool = sim.cool[id]
        start, duration = cool and cool[1] or 0, cool and cool[2] or 0
    elseif Worn(TOP) == id then
        start, duration = GetInventoryItemCooldown("player", TOP)
    elseif Worn(BOTTOM) == id then
        start, duration = GetInventoryItemCooldown("player", BOTTOM)
    elseif home then
        start, duration = C_Container.GetContainerItemCooldown(home.bag, home.slot)
    end
    if start and duration and not (issecretvalue and (issecretvalue(start) or issecretvalue(duration))) then
        cooldowns[id] = cooldowns[id] or {}
        cooldowns[id][1], cooldowns[id][2] = start, duration
    end
    local known = cooldowns[id]
    if not known or known[2] == 0 then return 0, 0 end
    return known[1], math.max(0, known[1] + known[2] - GetTime())
end

-- A lock ties one trinket to one slot. It only counts while you have it with you.
local function Locked(slot)
    local id = char.lock[slot]
    return id and Owned(id) and id or nil
end

local function LockedSlot(id)
    return char.lock[TOP] == id and TOP or char.lock[BOTTOM] == id and BOTTOM or nil
end

-- How long a trinket's effect lasts, read from its "Use:" text.
local effectTimes = {}
local function EffectTime(id)
    if effectTimes[id] then return effectTimes[id] end
    if (HZ.readAt[id] or -9) > GetTime() - 5 then return 0 end -- nothing found just now
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(id)
    if not data or not data.lines or #data.lines < 2 then return 0 end -- not loaded yet
    local best = 0
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if issecretvalue and issecretvalue(text) then return 0 end
        if text then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            if text:find("^%s*Use:") then
                text = text:gsub("%b()", ""):lower()
                for _, word in ipairs({ "for", "lasts", "next", "within", "or" }) do
                    for n, unit in text:gmatch(word .. " (%d+) (%a+)") do
                        n = tonumber(n)
                        if unit:find("^min") then best = math.max(best, n * 60)
                        elseif unit:find("^sec") then best = math.max(best, n) end
                    end
                end
            end
        end
    end
    if best > 0 then effectTimes[id] = best else HZ.readAt[id] = GetTime() end -- the text can load late
    return best
end

local function KeepTime(id) return char.keep[id] or sim and 4 or EffectTime(id) end

-- The list Ranked goes by: yours, or the one Auto ranking made for where you are.
function HZ.List() return char.auto and not sim and HZ.best or char.rank end

local function RankOf(id)
    for i, ranked in ipairs(HZ.List()) do
        if ranked == id then return i end
    end
end

local function Managed(slot)
    return char.ranked and not Locked(slot) and (char.rankSlots == "both" or char.rankSlots == slot)
end

local function Hold(slot, id)
    hold[slot] = char.ranked and id and { id = id, start = (CooldownOf(id)) } or nil
end

-- with ranked on, a trinket you put on yourself outside this panel
-- counts as a hand pick. Before, ranked swap took it straight off again.
function HZ.NoticeOutside(changed)
    if sim then return end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id, last, sent = Worn(slot), HZ.lastWorn[slot], HZ.sent[slot]
        if id and (changed == nil or changed == slot) then
            HZ.lastWorn[slot] = id
            local ours = queue[slot] == id or sent and sent[1] == id and GetTime() - sent[2] < 5
            local manual = queue[slot] and not auto[slot]
            if last and last ~= id and not ours and not manual and Managed(slot) and not (char.stealthSet and IsStealthed()) and not HZ.Riding() then
                if auto[slot] then ClearSlot(slot) end
                Hold(slot, id)
                Say(ItemName(id) .. " is held, because you put it on.", TEAL)
            end
        end
    end
end

function HZ.NoteWorn()
    if sim then return end
    for _, slot in ipairs({ TOP, BOTTOM }) do HZ.lastWorn[slot] = Worn(slot) or HZ.lastWorn[slot] end
end

local function RankPaused() return char.stealthSet and IsStealthed() or HZ.Riding() end

RankStep = function()
    if GetTime() < rankRetryAt then return end
    local fixed = false
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = Locked(slot)
        local only = id and char.lock[Other(slot)] == id and Worn(Other(slot)) == id and not bags[id] -- one left of two
        if id and Worn(slot) ~= id and queue[slot] ~= id and not only and not HZ.Resting(id) then
            queue[slot], auto[slot] = id, true
            tries, fixed = 0, true
        end
    end
    if fixed then
        if not InFight() then StartWorker() end
        Refresh()
    end
    if not char.ranked or RankPaused() then return fixed end
    local free, taken, now = {}, {}, GetTime()
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if Locked(slot) then taken[Locked(slot)] = true end
    end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local held, worn = hold[slot], Worn(slot)
        local manual = queue[slot] and not auto[slot]
        if held and not manual then
            local start, left = CooldownOf(held.id)
            if worn ~= held.id or (left > EQUIP_LOCK and start > held.start + 1) then
                hold[slot], held = nil, nil
            end
        end
        -- A trinket you just used stays on until its effect has run out.
        local working = false
        if worn then
            local start, left = CooldownOf(worn)
            working = left > 0 and cooldowns[worn][2] > EQUIP_LOCK and now - start < KeepTime(worn)
        end
        if Locked(slot) then
            if worn then taken[worn] = true end
        elseif manual then
            taken[queue[slot]] = true
        elseif held or working or not Managed(slot) then
            if worn then taken[worn] = true end
            if auto[slot] then ClearSlot(slot) end
        else
            table.insert(free, slot)
        end
    end

    -- Ready trinkets first, by rank. If there aren't enough, the highest ranked
    -- ones still cooling down fill in, so they're already on when they're ready.
    local best = {}
    for _, wantReady in ipairs({ true, false }) do
        for _, id in ipairs(HZ.List()) do
            if #best == #free then break end
            if Owned(id) and not taken[id] and (not HZ.Resting(id) or Worn(TOP) == id or Worn(BOTTOM) == id) then
                local _, left = CooldownOf(id)
                if (left <= EQUIP_LOCK) == wantReady then table.insert(best, id) end
            end
        end
    end

    -- Anything already on stays where it is; the rest fill the other slots.
    local open, changed = {}, false
    for _, slot in ipairs(free) do
        local keep
        for i, id in ipairs(best) do
            if Worn(slot) == id then keep = i end
        end
        if keep then
            table.remove(best, keep)
            if queue[slot] then ClearSlot(slot); changed = true end
        else
            table.insert(open, slot)
        end
    end
    -- A swap already on its way keeps its slot too.
    for i = #open, 1, -1 do
        for n, id in ipairs(best) do
            if queue[open[i]] == id then
                table.remove(best, n)
                table.remove(open, i)
                break
            end
        end
    end
    for i, slot in ipairs(open) do
        if best[i] then
            queue[slot], auto[slot] = best[i], true
            tries, changed = 0, true
        elseif queue[slot] then
            ClearSlot(slot)
            changed = true
        end
    end
    if HasQueue() and not InFight() then StartWorker() end
    if changed then Refresh() end
    return changed
end

local function SetRanked(on)
    if not on then char.auto = nil end
    char.ranked = on
    wipe(hold)
    HZ.NoteWorn() -- what's on already isn't a hand pick
    rankRetryAt = 0
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if auto[slot] then ClearSlot(slot) end
    end
    if on and #HZ.List() == 0 then
        Say("Ranked is on. Now add trinkets to the list.", GOLD)
    else
        Say(on and "Ranked swap is on." or "Ranked swap is off.", TEAL)
    end
    if on then RankStep() end
    Go()
end

local function AddRank(id)
    if RankOf(id) then return end
    if #char.rank >= MAX_RANKS then return Say("The ranked list holds " .. MAX_RANKS .. ".", GOLD) end
    table.insert(char.rank, id)
end

local function MoveRank(from, to)
    if not char.rank[from] or not char.rank[to] then return end
    table.insert(char.rank, to, table.remove(char.rank, from))
end

local function RanksChanged()
    Click(true)
    rankRetryAt = 0
    wipe(HZ.rest) -- you changed the list, so try them all again
    RankStep()
    Go()
end

---------------------------------------------------------------- picking by hand

local function WaitingText()
    return "Lined up. Goes on when combat drops."
end

local function Pick(id, slot)
    if not id then return end
    local stuck = Locked(slot) and slot or LockedSlot(id) == Other(slot) and Other(slot)
    if stuck then
        Say("The " .. SLOT_NAME[stuck] .. " slot is locked. Click its padlock to unlock.", GOLD)
        Pixel.Refuse(stuck)
        return
    end
    for _, s in ipairs({ TOP, BOTTOM }) do
        if auto[s] then ClearSlot(s) end
    end
    tries = 0
    if queue[slot] == id or Worn(slot) == id then
        if queue[slot] then Say("Swap cancelled."); Click(false)
        else Say(ItemName(id) .. " is already on (" .. SLOT_NAME[slot] .. ").", TEAL) end
        ClearSlot(slot)
        if Worn(slot) == id then Hold(slot, id) end
        Refresh()
        return
    end
    if queue[Other(slot)] == id then ClearSlot(Other(slot)) end
    queue[slot] = id
    char.before = nil
    Hold(slot, id)
    Click(true)
    if InFight() then Say(WaitingText(), GOLD)
    elseif HZ.Casting() then Say("Lined up. Goes on when your cast ends.", GOLD)
    elseif not sim and HZ.Dead() then Say("Lined up. Goes on when you're alive again.", GOLD) end
    Go()
end

-- clicking a pair again takes it back. Lined up in a fight, it is
-- called off. Already on, what you wore before it goes back on.
function Ease.PairOn(set)
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if set[slot] and Worn(slot) ~= set[slot] then return false end
    end
    return true
end
function Ease.PairWaiting(set)
    if not InFight() or not HasManual() then return false end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if (queue[slot] or set[slot] and Worn(slot)) ~= set[slot] then return false end
    end
    return true
end
-- What a click on this pair would put back, if it would.
function Ease.PairBack(index)
    local set, was = char.sets[index], char.before
    if not set or not was or was.pair ~= index or not Ease.PairOn(set) then return end
    for _, slot in ipairs({ TOP, BOTTOM }) do -- an empty slot can't be put back
        if was[slot] and was[slot] ~= Worn(slot) then return was end
    end
end

local function WearSet(index, byRule)
    local set = char.sets[index]
    if not set then
        if not byRule then
            Say("Put on two trinkets, then right-click " .. SET_NAMES[index] .. " to save them.", GOLD)
        end
        return
    end
    if byRule and HasManual() then return end -- your own pick wins
    local back
    if not byRule then
        if Ease.PairWaiting(set) then
            ClearQueue()
            wipe(hold)
            char.before = nil
            Say("Swap cancelled.")
            Click(false)
            RankStep()
            return Refresh()
        end
        -- A double-click means "put it on", not "on and off again".
        if GetTime() - (Ease.pairAt or -9) < 1.5 and Ease.pairLast == index and Ease.PairOn(set) then return end
        back = Ease.PairBack(index)
        set = back or set
        Ease.pairAt, Ease.pairLast = GetTime(), index
    end
    ClearQueue()
    tries = 0
    Scan()
    local missing, stuck
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = set[slot]
        if back and Managed(slot) then
            hold[slot] = nil -- the ranking takes this slot back
        elseif id and not Owned(id) then
            missing = id
        elseif id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            if Worn(slot) ~= id then queue[slot], auto[slot] = id, byRule end
            if not byRule then Hold(slot, id) end
        elseif id and Worn(slot) ~= id then
            stuck = Locked(slot) and slot or Other(slot)
        end
    end
    if not byRule then Click(true) end

    if back then
        char.before = nil
        if char.ranked then RankStep() end
    elseif HasQueue() then
        char.before = { pair = index, [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) }
    end
    if back and not missing then
        Say(char.ranked and "Ranked swap is choosing again." or InFight() and "What you wore before goes back on when combat drops."
            or "Putting back what you wore before.", TEAL)
    elseif missing then
        Say(ItemName(missing) .. " isn't in your bags.", GOLD)
    elseif not HasQueue() then
        if stuck and not byRule then
            Say("The " .. SLOT_NAME[stuck] .. " slot is locked. Click its padlock to unlock.", GOLD)
            Pixel.Refuse(stuck)
        elseif not byRule then Say(SET_NAMES[index] .. " is already on.", TEAL) end
    elseif InFight() then
        Say(SET_NAMES[index] .. ": " .. WaitingText(), GOLD)
    end
    Go()
end

-- Mounting puts the chosen profile on, and getting off puts back what you wore.
-- char.walk remembers both, so it also works across a reload or a loading screen.
-- Asked twice a second rather than told: the game doesn't always say you got off.
function HZ.Ride()
    if HZ.rode == nil then return end
    local now = HZ.Mounted()
    if now ~= HZ.rode then
        HZ.rode = now
        local set = now and char.sets[char.mountSet]
        if set and not HasManual() and (char.walk or not Ease.PairOn(set)) then
            char.walk = char.walk or { on = CopyTable(set), was = { [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) } }
            WearSet(char.mountSet, true)
        end
    end
    local walk = char.walk
    if now or not walk then return end
    -- A fight that will put another pair on at its end settles it by itself.
    local waiting = false
    if not (InFight() and not char.ranked and char.sets[char.afterSet]) then
        for _, slot in ipairs({ TOP, BOTTOM }) do
            local id, on = walk.was[slot], walk.on[slot]
            local held = hold[slot] and hold[slot].id == id -- picked by hand before you got on
            local manual = queue[slot] and not auto[slot] and queue[slot] ~= id
            if on and auto[slot] and queue[slot] == on then ClearSlot(slot) end -- it never got on
            if id and on and id ~= on and Worn(slot) == on and not manual and Owned(id) and not HZ.Resting(id)
                and not Locked(slot) and LockedSlot(id) ~= Other(slot) and (held or not Managed(slot)) then
                if queue[slot] ~= id then
                    queue[slot], auto[slot] = id, not held or nil
                    tries = 0
                end
                waiting = true
            end
        end
    end
    if waiting then return Go() end
    char.walk, char.before = nil, nil
    Refresh()
end

local function SaveSet(index)
    char.sets[index] = { [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) }
    if not next(char.sets[index]) then
        char.sets[index] = nil
        Say("You aren't wearing any trinkets to save.", GOLD)
    else
        Say(SET_NAMES[index] .. " saved with what you're wearing.", TEAL)
        Click(true)
        Pixel.Saved(index)
    end
    Refresh()
end

local function LeftCombat()
    RankStep()
    if not HasQueue() then
        if IsStealthed() and char.stealthSet then
            WearSet(char.stealthSet, true)
        elseif char.afterSet and not char.ranked and not HZ.Riding() then
            WearSet(char.afterSet, true)
        end
    end
    Go()
end

-- Ties a trinket to a slot, or frees it when slot is nil.
-- from: the slot it leaves, when two the same are on and it can't be told from the id.
local function SetLock(id, slot, from)
    local old = from or LockedSlot(id)
    if old then char.lock[old] = nil; ClearSlot(old); hold[old] = nil end
    if slot then
        char.lock[slot] = id
        ClearSlot(slot)
        if queue[Other(slot)] == id then ClearSlot(Other(slot)); hold[Other(slot)] = nil end
        hold[slot] = nil
        Say(ItemName(id) .. " is locked in the " .. SLOT_NAME[slot] .. " slot.", TEAL)
    else
        Say(ItemName(id) .. " is unlocked.")
    end
    Click(slot ~= nil)
    rankRetryAt = 0
    RankStep()
    Go()
end

local function ToggleLock(slot)
    local id = Locked(slot)
    if id then return SetLock(id, nil, slot) end
    if not Worn(slot) then return Say("There's no trinket there to lock.", GOLD) end
    SetLock(Worn(slot), slot, Worn(TOP) == Worn(BOTTOM) and slot or nil)
end

---------------------------------------------------------------- styles

-- Every style shares the same buttons and rules. A style only says what they
-- look like, where they sit and how they move.
local T                -- the style in use
local STYLE_ORDER = { "float", "rogue", "strike" }
local BLEED = .16      -- tile art is this much bigger than the tile on each side

local STYLES = {
    float = {
        name = "Balance",
        text = "F_Alata.ttf", bold = "F_Alata.ttf", grow = 1, outline = "OUTLINE",
        colors = { gold = { .96, .79, .5 }, teal = { 1, .91, .74 }, grey = { .93, .9, .85 }, ivory = { 1, .98, .94 }, fight = { 1, .5, .38 } },
        calm = { 1, .98, .94 },
        slot = { w = 78, h = 78, x = { 25, 205 }, y = -40, mask = "Ffloat_mask", base = "Ffloat_base", rim = "Ffloat_rim", lit = "Ffloat_lit",
            wait = { 1, .84, .55 }, locked = { 1, .91, .74 }, lock = { "BOTTOMLEFT", -8, -3 }, next = { 34, 34, 5, -5 }, hover = 1.03 },
        spot = { w = 36, h = 36, mask = "Fsro_mask", base = "Fsro_base", rim = "Fsro_rim", lit = "Fsro_lit", tint = { .86, .69, .42 }, wait = { 1, .84, .55 }, hover = 1.1 },
        main = { 308, 178 }, bench = { x = 25, y = -2, px = 44.4, py = 43, lean = 0, tail = 44, foot = "CENTER", footY = 3 },
        title = { "LEFT", 26, -20 }, rank = { 109, -42, 90, 44 }, gear = { 264, -20, 16 },
        sets = { { 24, -126 }, { 113, -126 }, { 202, -126 }, { 24, -152 }, { 113, -152 }, { 202, -152 }, w = 82, h = 23, align = "CENTER" },
        button = { file = "c_btn", margin = 10 },
        row = { file = "c_btn", margin = 10, color = { .18, .155, .13 } },
        switch = { track = "c_pill", margin = 8, knob = "c_knob", w = 32, h = 14, kw = 16, kh = 16, on = { .68, .48, .22 }, off = { .33, .3, .27 }, knobOn = { 1, .95, .84 }, knobOff = { .78, .74, .68 } },
        tone = { normal = { { .25, .22, .19 }, { 1, .98, .94 } }, light = { { .36, .31, .26 }, { 1, .98, .94 } }, on = { { .68, .48, .22 }, { 1, 1, 1 } } },
        ring = "ring128",
    },
    rogue = {
        name = "Rogue's kit",
        text = "D_Text.ttf", bold = "D_Bold.ttf", grow = 2,
        colors = { gold = { .74, .97, .27 }, teal = { .92, .95, .84 }, grey = { .81, .84, .7 }, ivory = { .92, .94, .85 }, fight = { .74, .97, .27 } },
        calm = { .92, .94, .85 },
        slot = { w = 70, h = 70, x = { 29, 209 }, y = -44, mask = "d_mask", base = "d_base", rim = "d_rim", lit = "d_lit",
            wait = { .72, .96, .24 }, locked = { .93, .95, .86 }, lock = { "TOPLEFT", -1, 1 }, next = { 34, 34, 4, -4 }, wipe = "d_wipe" },
        spot = { w = 36, h = 36, mask = "dp_mask", base = "dp_base", rim = "dp_rim", lit = "dp_lit", wait = { .72, .96, .24 }, hover = 1.08, wipe = "d_wipe" },
        main = { 308, 178 }, bench = { x = 25, y = -3, px = 44.4, py = 42, lean = 0, tail = 54, foot = "CENTER", footY = 2 },
        title = { "LEFT", 26, -20 }, rank = { 109, -44, 90, 44 }, gear = { 266, -19, 18 },
        sets = { { 24, -126 }, { 113, -126 }, { 202, -126 }, { 24, -152 }, { 113, -152 }, { 202, -152 }, w = 82, h = 23, align = "CENTER", file = "d_btn", margin = 9 },
        button = { file = "d_btn", margin = 9 },
        row = { file = "d_slot", margin = 8, color = { .215, .205, .165 } },
        switch = { track = "d_slot", margin = 7, knob = "d_knob", w = 38, h = 15, kw = 24, kh = 24, on = { .5, .74, .12 }, off = { .24, .23, .18 }, knobOn = { .82, 1, .42 }, knobOff = { .66, .65, .56 } },
        tone = { normal = { { .31, .29, .24 }, { .92, .94, .85 } }, light = { { .47, .44, .36 }, { .97, .98, .92 } }, on = { { .74, .97, .27 }, { .07, .09, .04 } } },
        ring = "d_ring",
    },
    strike = {
        name = "Strike",
        text = "E_Text.ttf", bold = "E_Bold.ttf", grow = 2,
        colors = { gold = { 1, 1, 1 }, teal = { 1, .72, .75 }, grey = { .93, .93, .95 }, ivory = { 1, 1, 1 }, fight = { 1, 1, 1 } },
        calm = { 1, 1, 1 },
        slot = { w = 86, h = 74, x = { 16, 206 }, y = -42, mask = "e_mask", base = "e_base", rim = "e_rim", lit = "e_lit", crop = .14,
            wait = { .93, .15, .25 }, locked = { 1, 1, 1 }, lock = { "TOPLEFT", 11, 3 }, next = { 40, 34, 9, 9, top = true }, wipe = "e_wipe", tag = true },
        spot = { w = 45, h = 36, mask = "e_mask", lit = "e_cell", wait = { 1, 1, 1 }, crop = .14, hover = 1.12, wipe = "e_wipe" },
        main = { 312, 178 }, bench = { x = 32, y = -6, px = 43.5, py = 42, lean = 8.93, tail = 42, foot = "LEFT", footY = 7 },
        title = { "LEFT", 26, -8 }, rank = { 109, -44, 90, 44 }, gear = { 280, -5, 18 },
        sets = { { 22, -125 }, { 115, -125 }, { 208, -125 }, { 16, -151 }, { 109, -151 }, { 202, -151 }, w = 90, h = 22, align = "CENTER", file = "e_pair", extra = 3 },
        button = { file = "e_btn", margin = 10, flat = true },
        row = { file = "e_btn", margin = 10, flat = true, color = { .15, .155, .19 } },
        switch = { track = "e_btn", margin = 8, flat = true, knob = "e_tab", w = 40, h = 16, kw = 21, kh = 16, on = { .91, .14, .23 }, off = { .3, .31, .37 }, knobOn = { 1, 1, 1 }, knobOff = { .74, .75, .8 } },
        tone = { normal = { { .16, .165, .2 }, { 1, 1, 1 } }, light = { { .27, .28, .33 }, { 1, 1, 1 } }, on = { { 1, 1, 1 }, { .08, .085, .1 } } },
        badge = "e_tab",
        ring = "ring",
    },
}

local skins = {}
-- Runs now if a style is already chosen, and again on every change of style.
-- One theme for each class. They share a build: a quiet surface, thin metal
-- lines, one accent, and their own way of changing a trinket.
do
    local function Hex(h) return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 } end
    local function Mix(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end
    local dark = { .04, .043, .05 }
    Ease.more = TrinketHelperThemes or { rows = {}, themes = {} } -- Themes.lua: the living themes
    local rows = {
        -- key, class, name, art, spare shape, round buttons, fonts and how much bigger they run, ink, accent, light metal, metal
        { "warrior", "WARRIOR", "Gunmetal", "w", "sq", false, "Marcellus", "Marcellus", 2, "dfe1e3", "d0705f", "e4e7ea", "8b929a" },
        { "paladin", "PALADIN", "Vigil", "p", "ar", false, "Garamond", "Cinzel", 1, "efe6d1", "e6c880", "fbeabd", "b8954f" },
        { "hunter", "HUNTER", "Bearing", "h", "ro", true, "Caslon", "Caslon", 0, "e3e4d8", "d9a566", "e8cfa4", "97774b" },
        { "razor", "ROGUE", "Razor", "d", "sq", false, "Spectral", "Spectral", 2, "dfddd6", "b5c67c", "dedfdc", "83857f" },
        { "priest", "PRIEST", "Eclipse", "i", "rd", true, "CormorantG", "CormorantG", 4, "ece8e2", "c6b3ea", "fbf6ec", "a69fae" },
        { "shaman", "SHAMAN", "Tidemark", "s", "sq", false, "Forum", "Forum", 3, "e0e8ea", "93c9da", "f0c9a8", "a87352" },
        { "mage", "MAGE", "Orrery", "m", "sq", false, "Bellefair", "Bellefair", 3, "e4eaf4", "9dc0f5", "f0f5fb", "8a9bb5" },
        { "warlock", "WARLOCK", "Covenant", "l", "rd", false, "CormorantG", "CormorantU", 4, "e9e0ec", "8fd0ac", "e0c9ec", "8a6f9c" },
        { "druid", "DRUID", "Herbarium", "u", "lf", false, "Garamond", "Garamond", 2, "e4e8da", "dca873", "e6dcae", "93895a" },
    }
    for _, t in ipairs(Ease.more.rows) do table.insert(rows, t) end
    for _, t in ipairs(rows) do
        local key, class, name, letter, shape, round, text, bold, grow = unpack(t, 1, 9)
        local ink, accent, bright, metal = Hex(t[10]), Hex(t[11]), Hex(t[12]), Hex(t[13])
        local live = Ease.more.themes[letter]
        local file, spare = "F" .. letter .. "_", "Fs" .. shape .. "_"
        local button = { file = round and "F_btnr" or "F_btn", margin = round and 12 or 6 }
        STYLES[key] = {
            name = name, fine = letter, class = class, live = live, liveKey = live and letter, rich = live and not live.plus, cool = live and live.cool and true or nil,
            text = "F_" .. text .. ".ttf", bold = "F_" .. bold .. ".ttf", grow = grow, caps = letter == "p" and -1 or grow,
            colors = { gold = accent, teal = bright, grey = Mix(ink, metal, .3), ivory = ink, fight = accent },
            calm = ink, metal = metal,
            slot = { w = 78, h = 78, x = { 25, 205 }, y = -40, mask = file .. "mask", base = file .. "base", rim = file .. "rim", lit = file .. "lit",
                wait = accent, locked = bright, lock = Ease.LockSpot[letter] or { "TOPLEFT", -8, 1 }, next = { 34, 34, 5, -5 }, hover = 1.02 },
            spot = { w = 36, h = 36, mask = spare .. "mask", base = spare .. "base", rim = spare .. "rim", lit = spare .. "lit", tint = metal, wait = accent, hover = 1.07 },
            main = { 308, 178 }, bench = { x = 25, y = -2, px = 44.4, py = 43, lean = 0, tail = letter == "l" and 52 or (letter == "s" or letter == "i") and 50 or 44, foot = "CENTER", footY = 3 },
            title = { "LEFT", 26, -20 }, rank = { 109, -42, 90, 44 }, gear = { 264, -20, 16 },
            sets = { { 24, -126 }, { 113, -126 }, { 202, -126 }, { 24, -152 }, { 113, -152 }, { 202, -152 }, w = 82, h = 23, align = "CENTER" },
            button = button, row = { file = button.file, margin = button.margin, color = Mix(dark, metal, .45) },
            switch = { track = "c_pill", margin = 8, knob = "c_knob", w = 32, h = 14, kw = 16, kh = 16, on = Mix(dark, accent, .7), off = Mix(dark, metal, .5), knobOn = Mix(accent, { 1, 1, 1 }, .75), knobOff = Mix(metal, { 1, 1, 1 }, .35) },
            tone = { normal = { Mix(dark, metal, .68), ink }, light = { Mix(dark, metal, .85), ink }, on = { accent, { 1, 1, 1 } } },
            ring = "ring128",
        }
        table.insert(STYLE_ORDER, key)
    end
    for _, key in ipairs({ "float", "rogue", "strike" }) do
        if Ease.more.themes[key] then STYLES[key].live, STYLES[key].liveKey = Ease.more.themes[key], key end
    end
end

-- The title sits in the middle with the question mark and the gear beside it, and
-- everything under it is nine lower, so nothing crowds the trinkets.
for _, look in pairs(STYLES) do
    look.title = { "CENTER", 0, look.title[3] }
    look.slot.y, look.rank[2], look.main[2] = look.slot.y - 9, look.rank[2] - 9, look.main[2] + 9
    for _, at in ipairs(look.sets) do at[2] = at[2] - 9 end
end

local function Skin(apply)
    table.insert(skins, apply)
    if T then apply(T) end
end

local function Art(parent, layer, file, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    if file then t:SetTexture(ART .. file) end
    return t
end

local function Slice(t, margin, flat)
    t:SetTextureSliceMargins(margin, flat and 0 or margin, margin, flat and 0 or margin)
end

-- kind is "slot" or "spot"; the mask shape follows the style.
local function Mask(parent, region, kind)
    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(region)
    Skin(function() mask:SetTexture(ART .. T[kind].mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end)
    return mask
end

-- Every word this add-on writes, and every surface that has to hold its words.
local Words, Boxes = {}, {}

local function Text(parent, size, how)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f.on = parent
    Skin(function()
        local bold = how == "bold" or how == "label"
        local flags = (how == "label" or T.outline and how ~= "window") and "OUTLINE" or ""
        f.file, f.size, f.flags = ART .. (bold and T.bold or T.text), size + (bold and T.caps or T.grow), flags
        if f:SetFont(f.file, f.size, flags) == false then
            f.file, f.size = STANDARD_TEXT_FONT, size
            f:SetFont(f.file, f.size, flags)
        end
        f.SetText, f.whole, f.seen = nil, nil, nil -- a new font means measuring again
    end)
    f:SetShadowOffset(1, -1)
    f:SetTextColor(1, 1, 1)
    table.insert(Words, f)
    return f
end

local function Tone(b, tone)
    tone = tone or b.tone or "normal"
    b.tone = tone
    local back, words = T.tone[tone][1], T.tone[tone][2]
    if b.bare then
        b.back:SetVertexColor(1, 1, 1)
        words = IVORY
    else
        b.back:SetVertexColor(back[1], back[2], back[3])
    end
    b.label:SetTextColor(words[1], words[2], words[3])
    b.label:SetShadowColor(0, 0, 0, words[1] < .5 and 0 or 1) -- dark words need no shadow
end

-- The surface behind the settings, the ranked list and the rogue's main panel.
-- How solid the backgrounds are. The two windows never go below 60%, because
-- they're all words. Buttons, trinkets, stitching and fight stripes stay as they are.
Ease.grounds = {}
function Ease.Fade()
    for ground, window in pairs(Ease.grounds) do
        local solid = T == STYLES.float and 1 or db.ground
        ground:SetAlpha(window and math.max(.6, solid) or solid)
    end
    Ease.motif:SetAlpha(.3 * db.ground)
end

local function Panel(frame, mainPanel, small)
    local window = not mainPanel and not small -- these never fade below 60%
    if not mainPanel then Boxes[frame] = 18 end
    local solid = Art(frame, "BACKGROUND")
    solid:SetPoint("TOPLEFT")
    solid:SetPoint("BOTTOMRIGHT")
    local grain = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    grain:SetTexture(ART .. "d_grain", "REPEAT", "REPEAT")
    grain:SetHorizTile(true)
    grain:SetVertTile(true)
    grain:SetPoint("TOPLEFT", 14, -4)
    grain:SetPoint("BOTTOMRIGHT", -14, 14)
    Ease.grounds[solid], Ease.grounds[grain] = window, window
    frame.stitch = Art(frame, "BORDER", "d_stitch")
    Slice(frame.stitch, 44)
    frame.stitch:SetTextureSliceMode(Enum.UITextureSliceMode.Tiled)
    frame.stitch:SetAllPoints()
    local band = Art(frame, "BORDER", "e_btn", 1)
    Slice(band, 10, true)
    band:SetVertexColor(.89, .13, .22)
    band:SetPoint("TOPLEFT", 14, -12)
    band:SetPoint("TOPRIGHT", -18, -12)
    band:SetHeight(26)
    frame.band = band
    -- The class themes: a surface and its engraved edge. The main panel grows
    -- with your trinkets, so its picture stretches only through its straight middle.
    local surface, edge = {}, {}
    if mainPanel then
        for k, list in ipairs({ surface, edge }) do
            for i = 1, 3 do
                list[i] = Art(frame, k == 1 and "BACKGROUND" or "BORDER", nil, k == 1 and -2 or 2)
                list[i]:SetTexCoord(0, 1, i == 1 and 0 or i == 2 and 220 / 380 or 294 / 380, i == 1 and 220 / 380 or i == 2 and 294 / 380 or 1)
            end
            list[1]:SetHeight(220)
            list[1]:SetPoint("TOPLEFT", -22, 40)
            list[1]:SetPoint("TOPRIGHT", 22, 40)
            list[3]:SetHeight(86)
            list[3]:SetPoint("BOTTOMLEFT", -22, -26)
            list[3]:SetPoint("BOTTOMRIGHT", 22, -26)
            list[2]:SetPoint("TOPLEFT", -22, -180)
            list[2]:SetPoint("BOTTOMRIGHT", 22, 60)
        end
        for i = 1, 3 do Ease.grounds[surface[i]] = false end
        Ease.motif = Art(frame, "BACKGROUND", nil, 1)
        Ease.motif:SetSize(300, 260)
        Ease.motif:SetPoint("TOP", 0, -5)
        Ease.edge = edge
    else
        surface[1], edge[1] = Art(frame, "BACKGROUND", nil, -2), Art(frame, "BORDER", nil, 2)
        for _, t in ipairs({ surface[1], edge[1] }) do
            Slice(t, 40)
            t:SetAllPoints()
        end
        Ease.grounds[surface[1]] = window
    end
    Skin(function()
        for k, list in ipairs({ surface, edge }) do
            for _, t in ipairs(list) do
                t:SetShown(T.fine ~= nil)
                if T.fine then t:SetTexture(ART .. "F" .. T.fine .. (mainPanel and (k == 1 and "_ground" or "_frame") or k == 1 and "_sheet" or "_line")) end
            end
        end
        if mainPanel then
            Ease.motif:SetShown(T.fine ~= nil and not T.rich)
            if T.fine and not T.rich then
                Ease.motif:SetTexture(ART .. "F" .. T.fine .. "_motif")
                Ease.motif:SetVertexColor(unpack(T.metal))
            end
            if T.fine then for _, t in ipairs(edge) do t:SetVertexColor(1, 1, 1) end end
        end
    end)
    Skin(function()
        local rogue = T == STYLES.rogue
        solid:SetShown((rogue or not mainPanel) and not T.fine)
        solid:SetTexture(ART .. (rogue and "d_panel" or T == STYLES.strike and "e_panel" or "c_panel"))
        Slice(solid, rogue and 44 or T == STYLES.strike and 10 or 20)
        grain:SetShown(rogue)
        frame.stitch:SetShown(rogue)
        frame.stitch:SetVertexColor(.56, .61, .44)
        band:SetShown(T == STYLES.strike and not mainPanel)
    end)
end

---------------------------------------------------------------- word watch

-- No word sticks out of its box. The game draws letters in whole pixels, rounded
-- up, so words come out wider than the font says and differ from screen to
-- screen. So the game measures them here. One that doesn't fit is made to fit at
-- once and written down in TrinketHelperDB.misfits. The same watch runs in every
-- test, where it may never find one.

local function Fine(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if issecretvalue and issecretvalue(v) or type(v) ~= "number" then return false end
    end
    return true
end

local function BoxOf(f)
    local frame = f.on
    while frame and frame ~= UIParent do
        if Boxes[frame] then return frame end
        frame = frame:GetParent()
    end
end

local function NoteMisfit(words, over, what)
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("TrinketHelper", "Version") or "?"
    if not db.misfits or db.misfitsOf ~= version then db.misfits, db.misfitsOf = {}, version end
    local key = db.style .. ": " .. words
    for _, m in ipairs(db.misfits) do
        if m.key == key then m.times = m.times + 1 return end
    end
    if #db.misfits < 40 then
        table.insert(db.misfits, { key = key, what = what, over = math.floor(over * 10 + .5) / 10, times = 1,
            scale = math.floor(main:GetEffectiveScale() * 1000 + .5) / 1000 })
    end
end

-- Smaller first, down to three quarters. If that isn't enough, fewer words.
local function Squeeze(f, words, room)
    local plain = f.SetText
    local size, short = f.size, words
    while size > f.size * .76 and f:GetUnboundedStringWidth() > room do
        size = size - 1
        f:SetFont(f.file, size, f.flags)
    end
    while short:find("%s") and f:GetUnboundedStringWidth() > room do
        short = short:gsub("%s+%S*$", "")
        plain(f, short .. "...")
    end
    f.whole = words
    f.SetText = function(self, now)
        if now == self.whole then return end
        self.SetText, self.whole = nil, nil
        self:SetFont(self.file, self.size, self.flags)
        self:SetText(now)
    end
end

local function Measure(f, words, box)
    local left, right, l, r = f:GetLeft(), f:GetRight(), box:GetLeft(), box:GetRight()
    local real, whole = f:GetStringWidth(), f:GetUnboundedStringWidth()
    if not Fine(left, right, l, r, real, whole) then return end
    local edge = type(Boxes[box]) == "function" and Boxes[box]() or Boxes[box]
    if f.lines then
        -- Wrapped words may use every line they have, less a little for the ragged end.
        local room = (right - left) * f.lines * .9
        if whole > room then
            NoteMisfit(words, whole - room, "too long")
            Squeeze(f, words, room)
        end
        return
    end
    if f.names then return end -- item names have a set width and end in dots by design
    local side = f:GetJustifyH()
    if real < right - left - .5 then
        if side == "LEFT" then right = left + real
        elseif side == "RIGHT" then left = right - real
        else left, right = (left + right - real) / 2, (left + right + real) / 2 end
    end
    local over = math.max(right - (r - edge), l + edge - left)
    if over > .5 then
        NoteMisfit(words, over, "sticks out")
        local point = tostring((f:GetPoint(1)))
        local middle = (left + right) / 2
        local room = point:find("LEFT") and r - edge - left or point:find("RIGHT") and right - l - edge
            or 2 * math.min(middle - l - edge, r - edge - middle)
        if room > 16 then Squeeze(f, words, room) end
    end
end

local function WatchWords()
    for _, f in ipairs(Words) do
        local words = f:IsVisible() and f:GetText() or nil
        if words == "" or words and issecretvalue and issecretvalue(words) then words = nil end
        if words ~= f.seen then
            f.seen = words
            local box = words and BoxOf(f)
            if box then
                Measure(f, words, box)
                f.seen = f:GetText()
            end
        end
    end
end

---------------------------------------------------------------- motion

local tweens, bits = {}, {}
local fx, driver
local clock = 0

local function Moving() return db.motion and not Pixel.stopping and main and main:IsVisible() end
local function EaseOut(k) return 1 - (1 - k) ^ 3 end
local function EaseBoth(k) return k * k * (3 - 2 * k) end
local function Spring(k) return 1 - math.cos(k * math.pi * 2.3) * math.exp(-4.6 * k) * (1 - k) end

-- Runs step(0..1) over some seconds. A new tween with the same key replaces the old.
local function Tween(owner, key, seconds, step, done, delay)
    for i = #tweens, 1, -1 do
        if tweens[i].owner == owner and tweens[i].key == key then table.remove(tweens, i).gone = true end
    end
    if not Moving() then
        step(1)
        if done then done() end
        return
    end
    table.insert(tweens, { owner = owner, key = key, t = -(delay or 0), seconds = seconds, step = step, done = done })
    if not delay then step(0) end
end

-- One short-lived shape: a ring, puff of smoke, drop, shard or slash.
local function Emit(o)
    if not Moving() or #bits > 160 or not o.to:IsVisible() then return end -- nothing for a button that's folded away
    -- In the class themes the rings around a worn trinket stay behind the words.
    local layer = T.fine and o.to.slot and Pixel.behind or fx
    local t = table.remove(layer.spare) or layer:CreateTexture(nil, "ARTWORK")
    t:SetTexture(ART .. o.art)
    t:SetVertexColor(o.c[1], o.c[2], o.c[3])
    t:SetAlpha(0)
    t:Show()
    o.t, o.tex, o.spare = -(o.delay or 0), t, layer.spare
    o.x, o.y, o.vx, o.vy, o.turn = o.x or 0, o.y or 0, o.vx or 0, o.vy or 0, o.turn or 0
    table.insert(bits, o)
end

local DRAW = {
    ring = function(o, t, f)
        local size = o.from + (o.to - o.from) * EaseOut(1 - f)
        t:SetSize(size * (o.wide or 1), size)
        t:SetAlpha(f)
    end,
    smoke = function(o, t, f)
        local size = o.size * (1.7 - f)
        t:SetSize(size, size)
        t:SetAlpha(math.sin(f * math.pi) * .85)
    end,
    drop = function(o, t, f)
        t:SetSize(o.size * 3, o.size * 1.5)
        t:SetRotation(math.atan2(o.vy, o.vx))
        t:SetAlpha(math.min(1, f * 2))
    end,
    shard = function(o, t, f)
        t:SetSize(o.size, o.size)
        t:SetRotation(o.turn)
        t:SetAlpha(math.min(1, f * 2))
    end,
}

local function Burst(count, make)
    for i = 1, count do
        local a = i / count * math.pi * 2 + math.random() * .4 - .2
        Emit(make(math.cos(a), math.sin(a), a))
    end
end
local function Between(a, b) return a + math.random() * (b - a) end

-- Slashes grow from one end, so they carry their own centre.
local function Slash(to, angle, length, thick, color, life, delay)
    local dx, dy = math.cos(angle), math.sin(angle)
    Emit({ to = to, art = "slash", c = color, life = life, delay = delay, draw = function(o, t, f)
        local long = math.max(1, length * EaseOut(math.min(1, (1 - f) * 2.6)))
        t:SetSize(long, math.max(1, thick * f))
        t:SetRotation(angle)
        o.x, o.y = dx * (long - length) / 2, dy * (long - length) / 2
        t:SetAlpha(math.min(1, f * 1.6))
    end })
end

-- A tile's picture lives on its own frame, so it can move even while the game
-- keeps the button itself locked in combat.
local function Pose(b)
    if not b.w then return end
    local k = (b.hoverSize or 1) * (b.scale or 1)
    b.art:SetSize(math.max(1, b.w * k * (b.flip or 1)), math.max(1, b.h * k))
    b.art:ClearAllPoints()
    b.art:SetPoint("CENTER", b.dx or 0, b.dy or 0)
end

local function Pop(b, seconds, curve)
    b.flip, b.dx = 1, 0 -- a move this one cuts short must not leave its turn or shake behind
    Tween(b, "pop", seconds, function(k) curve(k); Pose(b) end)
end

local function Animate(dt)
    clock = clock + dt
    local running = {}
    for i, a in ipairs(tweens) do running[i] = a end
    for _, a in ipairs(running) do
        a.t = a.t + dt
        if a.t >= 0 and not a.gone then -- one that ended or was replaced this frame stays ended
            local k = math.min(1, a.t / a.seconds)
            if k == 1 then
                for i = #tweens, 1, -1 do if tweens[i] == a then table.remove(tweens, i) end end
            end
            a.step(k)
            if k == 1 and a.done then a.done() end
        end
    end
    for i = #bits, 1, -1 do
        local o = bits[i]
        o.t = o.t + dt
        if o.t >= 0 then
            local f = 1 - o.t / o.life
            if f <= 0 or not o.to:IsVisible() then
                o.tex:Hide()
                o.tex:SetRotation(0)
                table.insert(o.spare, o.tex)
                table.remove(bits, i)
            else
                o.vy = o.vy - (o.fall or 0) * dt
                if o.drag then
                    local slow = math.exp(-o.drag * dt)
                    o.vx, o.vy = o.vx * slow, o.vy * slow
                end
                o.x, o.y, o.turn = o.x + o.vx * dt, o.y + o.vy * dt, o.turn + (o.spin or 0) * dt
                local draw = o.draw or DRAW[o.art] or DRAW.ring
                draw(o, o.tex, f)
                o.tex:ClearAllPoints()
                o.tex:SetPoint("CENTER", o.to, "CENTER", o.x, o.y)
            end
        end
    end
end

local function StopMotion()
    local running = tweens
    tweens = {}
    Pixel.stopping = true -- so the last step of one move doesn't start another
    for _, a in ipairs(running) do
        a.gone = true
        a.step(1)
        if a.done then a.done() end
    end
    Pixel.stopping = nil
    for i = #bits, 1, -1 do
        bits[i].tex:Hide()
        bits[i].tex:SetRotation(0)
        table.insert(bits[i].spare, bits[i].tex)
        table.remove(bits, i)
    end
    -- What floats and throbs all the time comes to rest too.
    for _, b in pairs(equipped) do
        b.dy, b.next.dy, b.next.scale = 0, 0, 1
        b.lit:SetAlpha(1)
        Pose(b)
        Pose(b.next)
    end
end

local GREEN, DEEP, SMOKE = { .72, .96, .24 }, { .43, .64, .09 }, { .1, .12, .075 }
local WHITE, RED, BLACK = { 1, 1, 1 }, { .91, .14, .23 }, { .08, .085, .1 }

local function Puff(to, count, size)
    Burst(count, function(x, y)
        return { to = to, art = "smoke", c = SMOKE, x = x * 6, y = y * 6, vx = x * 26, vy = y * 26 + 10,
            size = Between(size * .8, size * 1.25), life = Between(.5, .85) }
    end)
end
local function Splash(to, count, speed)
    Burst(count, function(x, y)
        return { to = to, art = "drop", c = math.random() < .7 and GREEN or DEEP, vx = x * Between(speed * .5, speed),
            vy = y * Between(speed * .5, speed) + 55, fall = 380, size = Between(4, 7.5), life = Between(.55, .9) }
    end)
end
local function Shards(to, count, speed)
    Burst(count, function(x, y, a)
        local pick = math.random(3)
        return { to = to, art = "shard", c = pick == 1 and RED or pick == 2 and WHITE or BLACK, vx = x * Between(speed * .5, speed),
            vy = y * Between(speed * .4, speed * .8), drag = 3.2, turn = a, spin = Between(-9, 9), size = Between(8, 17), life = Between(.35, .7) }
    end)
end
local function Ring(to, from, till, color, life, delay)
    Emit({ to = to, art = T.ring, c = color, from = from, to_ = till, life = life, delay = delay, draw = function(o, t, f)
        local size = from + (till - from) * EaseOut(1 - f)
        t:SetSize(size, size)
        t:SetAlpha(f)
    end })
end

-- What each style does when something happens to a worn trinket.
local MOVES = {
    float = {
        land = function(b)
            Ring(b, 78, 150, WHITE, .6)
            Pop(b, .62, function(k) b.scale = .5 + .5 * Spring(k) end)
        end,
        use = function(b)
            for i = 0, 2 do Ring(b, 60, 165, WHITE, .7, i * .12) end
            Pop(b, .45, function(k) b.scale = .8 + .2 * Spring(k) end)
        end,
        ready = function(b, size) Ring(b, size * .9, size * 1.8, STYLES.float.colors.teal, .6) end,
        lock = function(b)
            Ring(b, 150, 84, WHITE, .34)
            Pop(b, .4, function(k) b.scale = 1 - .09 * math.sin(k * math.pi) end)
        end,
        fight = function() end,
    },
    rogue = {
        land = function(b)
            Puff(b, 8, 46)
            Splash(b, 18, 135)
            Ring(b, 78, 128, GREEN, .55)
            Pop(b, .5, function(k)
                b.flip = math.max(.04, math.abs(math.cos((1 - EaseOut(k)) * math.pi)))
                b.scale = .65 + .35 * Spring(k)
            end)
        end,
        use = function(b)
            Splash(b, 22, 160)
            Ring(b, 40, 135, GREEN, .5)
            Pop(b, .3, function(k) b.scale = .88 + .12 * EaseOut(k) end)
        end,
        ready = function(b)
            for _ = 1, 6 do
                Emit({ to = b, art = "drop", c = GREEN, vx = Between(-32, 32), vy = Between(55, 110), fall = 300, size = 4, life = .6 })
            end
        end,
        lock = function(b)
            Ring(b, 140, 80, STYLES.rogue.colors.teal, .34)
            Pop(b, .4, function(k) b.scale = 1 - .08 * math.sin(k * math.pi) end)
        end,
        fight = function(on)
            if on then return end
            for _ = 1, 12 do
                Emit({ to = main, art = "smoke", c = SMOKE, x = Between(-120, 120), y = Between(-140, 0), vx = Between(-24, 24),
                    vy = Between(18, 48), size = Between(55, 100), life = Between(.7, 1.2) })
            end
        end,
    },
    strike = {
        land = function(b)
            Slash(b, .55, 205, 26, WHITE, .38)
            Slash(b, .62, 230, 13, RED, .42, .07)
            Shards(b, 16, 270)
            Pop(b, .28, function(k)
                b.scale = k < .5 and 1.6 - 1.34 * k or .93 + .14 * (k - .5)
                b.dx = math.sin(k * 26) * 5 * (1 - k)
            end)
        end,
        use = function(b)
            Slash(b, .7, 165, 24, WHITE, .34)
            Slash(b, -.7, 165, 24, WHITE, .34, .08)
            Shards(b, 12, 250)
            Pop(b, .2, function(k) b.scale = .86 + .14 * k end)
        end,
        ready = function(b, size) Slash(b, .5, size * 1.6, 9, WHITE, .3) end,
        lock = function(b)
            Slash(b, 0, 150, 18, WHITE, .3)
            Pop(b, .24, function(k) b.scale = 1 - .1 * math.sin(k * math.pi) end)
        end,
        fight = function(on)
            Slash(main.bar, 0, 330, 20, WHITE, .4)
            if on then
                Tween(main, "shout", .22, function(k)
                    main.title:ClearAllPoints()
                    main.title:SetPoint("CENTER", main, "TOP", -12 * (1 - EaseOut(k)), T.title[3] - 8)
                end)
            end
        end,
    },
}

---------------------------------------------------------------- class theme motion

-- Slow and exact: thin lines, soft dust, nothing bounces.
local function Clamp(k) return math.min(1, math.max(0, k)) end

local function Motes(to, count, color, up)
    for _ = 1, count do
        local size = Between(3, 7)
        Emit({ to = to, art = "F_mote", c = color, x = Between(-36, 36), y = Between(-32, 32), vx = Between(-6, 6), vy = Between(5, 17) * (up or 1),
            life = Between(.9, 1.8), delay = math.random() * .3, draw = function(_, t, f)
                t:SetSize(size, size)
                t:SetAlpha(math.sin(f * math.pi) * .8)
            end })
    end
end

-- A drawn ring (marks, scales) that turns into place and fades.
local function Dial(to, art, size, color, turn, life)
    Emit({ to = to, art = art, c = color, life = life, draw = function(_, t, f)
        local k = EaseBoth(math.min(1, (1 - f) * 1.6))
        t:SetSize(size * (1.22 - .22 * k), size * (1.22 - .22 * k))
        t:SetRotation(turn * (1 - k))
        t:SetAlpha(math.min(1, f * 3) * math.min(1, (1 - f) * 8))
    end })
end

function Pixel.BuildFine(b)
    b.ghosts = {}
    local slot = Mask(b.art, b.art, "slot")
    for i = 1, 6 do -- copies of the old or new picture, each with its own cut-out
        local g = b.art:CreateTexture(nil, "ARTWORK", nil, 1)
        g.cut = b.art:CreateMaskTexture()
        g:AddMaskTexture(slot)
        g:AddMaskTexture(g.cut)
        g:Hide()
        b.ghosts[i] = g
    end
    b.disc, b.band = Art(b.art, "ARTWORK", "F_disc", 2), Art(b.art, "ARTWORK", "F_band", 2)
    for _, t in ipairs({ b.disc, b.band }) do
        t:AddMaskTexture(slot)
        t:Hide()
    end
    -- Light that runs once around the rim, and the druid's stem. The game's own
    -- clock sweep draws both.
    for _, name in ipairs({ "trace", "stem" }) do
        local c = CreateFrame("Cooldown", nil, b.art, "CooldownFrameTemplate")
        b[name] = c
        c:SetPoint("CENTER")
        c:EnableMouse(false)
        c:SetReverse(true)
        c:SetDrawBling(false)
        c:SetDrawEdge(false)
        c:SetHideCountdownNumbers(true)
        c:Hide()
    end
    Skin(function()
        Pixel.EndChange(b)
        if not T.fine then return end
        b.trace:SetSize(T.slot.w * (1 + BLEED * 2), T.slot.h * (1 + BLEED * 2))
        b.trace:SetSwipeTexture(ART .. T.slot.lit)
        b.trace:SetSwipeColor(1, 1, 1, 1)
        b.stem:SetSize(112, 112)
        b.stem:SetSwipeTexture(ART .. "F_stem")
        b.stem:SetSwipeColor(T.slot.locked[1], T.slot.locked[2], T.slot.locked[3], 1)
    end)
end

function Pixel.Sweep(b, name, seconds, delay)
    local c, begun = b[name], false
    if not c or not Moving() then return end
    Tween(b, name, seconds, function(k)
        if not begun then
            begun = true
            c:SetCooldown(GetTime(), seconds * 1.02)
            c:Show()
        end
        c:SetAlpha(k < .65 and 1 or (1 - k) / .35)
    end, function() c:Hide() end, delay)
end

-- cut is the shape it shows through; size is how big that shape is, in slots.
function Pixel.Ghost(b, i, id, cut, size)
    local g, crop = b.ghosts[i], T.slot.crop or 0
    g:SetTexture(ItemIcon(id))
    g:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
    g:ClearAllPoints()
    g:SetAllPoints(b.art)
    g:SetAlpha(1)
    g.cut:SetTexture(ART .. (cut or "white"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    Pixel.Cut(b, g, size or 1.7)
    g:Show()
    return g
end
function Pixel.Cut(b, g, size, point)
    g.cut:ClearAllPoints()
    g.cut:SetPoint("CENTER", b.art, point or "CENTER", 0, 0)
    g.cut:SetSize(math.max(.1, b.w * size), math.max(.1, b.h * size))
end
function Pixel.IconAt(b, size, up)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("CENTER", b.art, "CENTER", 0, up or 0)
    b.icon:SetSize(b.w * size, b.h * size)
end
function Pixel.EndChange(b)
    b.changing = nil
    for _, g in ipairs(b.ghosts) do g:Hide() end
    b.disc:Hide()
    b.band:Hide()
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints(b.art)
    b.icon:SetAlpha(1)
    if b.liveEnd then b.liveEnd() end
end

-- { seconds, start, step }. In step, t is seconds so far and once(n) is true the
-- first time its moment has passed.
Pixel.CHANGE = {
    w = { .75, function(b, old) if old then Pixel.Ghost(b, 1, old) end end, function(b, t, once, accent, metal)
        b.ghosts[1]:SetAlpha(1 - Clamp(t / .26))
        local k = Clamp((t - .14) / .4)
        Pixel.IconAt(b, 1.32 - .32 * k * k * k)
        b.icon:SetAlpha(Clamp((t - .14) / .3))
        if once(.54) then
            Pixel.Sweep(b, "trace", .6)
            Ring(b, 82, 116, metal, .7)
            Motes(b, 7, metal)
        end
    end },
    p = { 1, function(b, old) if old then Pixel.Ghost(b, 1, old) end b.band:Show() end, function(b, t, once, accent)
        local k, g = EaseBoth(Clamp(t / .9)), b.ghosts[1]
        g:ClearAllPoints()
        g:SetPoint("BOTTOM", b.art, "BOTTOM", 0, 0)
        g:SetSize(b.w, math.max(.1, b.h * (1 - k)))
        g:SetTexCoord(.07, .93, .07 + .86 * k, .93)
        g:SetAlpha(k < 1 and 1 or 0)
        b.band:SetVertexColor(1, .95, .8)
        b.band:SetSize(b.w, 24)
        b.band:ClearAllPoints()
        b.band:SetPoint("CENTER", b.art, "TOP", 0, -b.h * k)
        b.band:SetAlpha(1 - Clamp((t - .84) / .12))
        if once(.62) then Pixel.Sweep(b, "trace", .8); Motes(b, 10, accent, -.5) end
    end },
    h = { .96, function(b, old, new, _, accent)
        if old then Pixel.Ghost(b, 1, old, "F_round") end
        Pixel.Ghost(b, 2, new, "F_round", 0)
        b.icon:SetAlpha(0)
        Dial(b, "F_marks", 112, accent, 1.4, 1.2)
    end, function(b, t, once)
        Pixel.Cut(b, b.ghosts[1], 1.05 * (1 - EaseBoth(Clamp(t / .4))))
        Pixel.Cut(b, b.ghosts[2], 1.05 * EaseBoth(Clamp((t - .44) / .48)))
        if once(.88) then Pixel.Sweep(b, "trace", .6) end
    end },
    d = { .9, function(b, old, _, _, _, metal)
        if old then Pixel.Ghost(b, 1, old, "F_cut1", 1); Pixel.Ghost(b, 2, old, "F_cut2", 1) end
        Slash(b, .785, 128, 5, metal, .45)
    end, function(b, t, once)
        local k = Clamp((t - .2) / .65)
        k = EaseBoth(k)
        for i = 1, 2 do
            local g, way = b.ghosts[i], i == 1 and -1 or 1
            g:ClearAllPoints()
            g:SetPoint("CENTER", b.art, "CENTER", way * 12 * k, -way * 7 * k)
            g:SetSize(b.w, b.h)
            g.cut:ClearAllPoints()
            g.cut:SetPoint("CENTER", b.art, "CENTER", way * 12 * k, -way * 7 * k)
            g:SetAlpha(1 - k)
        end
        if once(.62) then Pixel.Sweep(b, "trace", .6) end
    end },
    i = { 1.3, function(b, old) if old then Pixel.Ghost(b, 1, old) end b.disc:SetSize(b.w * 1.06, b.h * 1.06); b.disc:Show() end, function(b, t, once, accent, metal)
        local x = t < .55 and -1.1 * (1 - EaseBoth(Clamp(t / .55))) or 1.1 * EaseBoth(Clamp((t - .72) / .56))
        b.disc:ClearAllPoints()
        b.disc:SetPoint("CENTER", b.art, "CENTER", x * b.w, 0)
        if once(.6) then
            b.ghosts[1]:Hide()
            for i = 0, 2 do Ring(b, 80, 92 + i * 13, i == 0 and metal or accent, .9 + i * .2) end
        end
    end },
    s = { .9, function(b, old, new, into, accent)
        if old then Pixel.Ghost(b, 1, old) end
        Pixel.Ghost(b, 2, new, "F_round", 0)
        b.icon:SetAlpha(0)
        for i = 0, 3 do Ring(b, 8, 122, accent, 1.1, .1 + i * .13) end
        local x, y = (into or b):GetCenter()
        local x2, y2 = b:GetCenter()
        if not into or not x or not x2 then return end
        -- A thread of lightning, drawn in short straight pieces.
        x, y = x - x2, y - y2
        local px, py = x, y
        for i = 1, 8 do
            local k = i / 8
            local qx, qy = x * (1 - k) + (i < 8 and Between(-6, 6) or 0), y * (1 - k) + (i < 8 and Between(-6, 6) or 0)
            local long, angle = math.sqrt((qx - px) ^ 2 + (qy - py) ^ 2), math.atan2(qy - py, qx - px)
            Emit({ to = b, art = "slash", c = accent, x = (px + qx) / 2, y = (py + qy) / 2, life = .42, draw = function(_, tex, f)
                tex:SetSize(math.max(1, long * 1.35), 3.4)
                tex:SetRotation(angle)
                tex:SetAlpha(f * (.6 + .4 * math.sin(f * 60)))
            end })
            px, py = qx, qy
        end
    end, function(b, t, once)
        b.ghosts[1]:SetAlpha(1 - Clamp(t / .62))
        Pixel.Cut(b, b.ghosts[2], 1.1 * EaseOut(Clamp((t - .1) / .76)))
        if once(.58) then Pixel.Sweep(b, "trace", .7) end
    end },
    m = { 1, function(b, old, _, _, accent)
        if old then for i = 1, 6 do Pixel.Ghost(b, i, old, "F_wedge" .. i, 1.7) end end
        Dial(b, "F_ticks", 116, accent, 1.2, 1.5)
        Dial(b, "F_ticks2", 122, accent, -1.2, 1.5)
    end, function(b, t, once, _, metal)
        for i = 1, 6 do b.ghosts[i]:SetAlpha(1 - Clamp((t - .12 - i * .095) / .28)) end
        if once(.74) then Pixel.Sweep(b, "trace", .7); Motes(b, 6, metal) end
    end },
    l = { .96, function(b, old, _, _, accent)
        if old then Pixel.Ghost(b, 1, old) end
        b.icon:SetAlpha(0)
        for i = 1, 14 do
            Emit({ to = b, art = "smoke", c = i % 5 == 0 and accent or { .085, .05, .11 }, x = Between(-30, 30), y = Between(-42, -14), vx = Between(-6, 6),
                vy = Between(22, 46), size = Between(24, 42), life = Between(.9, 1.5), delay = math.random() * .45 })
        end
    end, function(b, t, once)
        local k, g = Clamp(t / .44), b.ghosts[1]
        g:ClearAllPoints()
        g:SetPoint("CENTER", b.art, "CENTER", 0, -28 * k * k)
        g:SetSize(b.w, b.h)
        g:SetAlpha(1 - k)
        local rise = Clamp((t - .34) / .6)
        Pixel.IconAt(b, 1, -22 * (1 - EaseOut(rise)))
        b.icon:SetAlpha(rise)
        if once(.46) then Pixel.Sweep(b, "trace", .8) end
    end },
    u = { .95, function(b, old, new)
        if old then Pixel.Ghost(b, 1, old) end
        Pixel.Ghost(b, 2, new, "F_round", 0)
        b.icon:SetAlpha(0)
        Pixel.Sweep(b, "stem", 1.5)
    end, function(b, t, once, accent)
        b.ghosts[1]:SetAlpha(1 - Clamp(t / .9))
        Pixel.Cut(b, b.ghosts[2], 3 * EaseBoth(Clamp(t / .92)), "BOTTOMLEFT")
        if once(.7) then Motes(b, 8, accent) end
    end },
}

function Pixel.Change(b, old, new, into)
    local how = Pixel.CHANGE[T.liveKey or T.fine]
    local accent, metal, passed = T.slot.wait, T.slot.locked, {}
    Pixel.EndChange(b)
    b.changing = true
    how[2](b, old, new, into, accent, metal)
    Tween(b, "change", how[1], function(k)
        if not b.changing then return end
        local t = k * how[1]
        how[3](b, t, function(at)
            if t < at or passed[at] then return false end
            passed[at] = true
            return true
        end, accent, metal)
    end, function()
        Pixel.EndChange(b)
        -- Putting on a usable trinket starts its 30 second lock. The shade for that waits for the picture.
        Tween(b, "veil", .3, function(k) b.veil:SetAlpha(.7 * k) end)
    end)
end

Pixel.quiet = {
    land = function(b) Pixel.Sweep(b, "trace", .6) end,
    use = function(b)
        Pixel.Sweep(b, "trace", .6)
        Ring(b, 80, 128, T.slot.wait, 1)
        Ring(b, 80, 142, T.slot.locked, 1, .16)
        Motes(b, 7, T.slot.wait)
    end,
    ready = function(b, size)
        if b.trace then Pixel.Sweep(b, "trace", .9) else Ring(b, size * 1.05, size * 1.6, T.slot.wait, .9) end
    end,
    lock = function(b) Pixel.Sweep(b, "trace", .5) end,
    -- The metal edge warms to the accent while you fight.
    fight = function(on)
        local c = T.slot.wait
        Tween(main, "warm", .9, function(k)
            if not T.fine then return end
            k = on and k or 1 - k
            for _, t in ipairs(Ease.edge) do t:SetVertexColor(1 + (c[1] * 1.15 - 1) * k, 1 + (c[2] * 1.15 - 1) * k, 1 + (c[3] * 1.15 - 1) * k) end
        end)
    end,
}
for key, look in pairs(STYLES) do look.moves = look.fine and Pixel.quiet or MOVES[key] end
do
    for letter in pairs(Ease.more.themes) do Pixel.CHANGE[letter] = Ease.more.Changer(letter) end
    for _, look in pairs(STYLES) do
        if look.live then
            local was = look.moves
            look.moves = setmetatable({
                use = function(b) if Moving() then Ease.more.Used(b) else was.use(b) end end,
                ready = function(b, size) if Moving() and Ease.more.Live then Ease.more.Ready(b) else was.ready(b, size) end end,
            }, { __index = was })
        end
    end
end

-- Travelling pictures, used by the styles where a trinket visibly moves.
local flyers = {}
local function Fly(icon, from, to, big, small, seconds, curve, hop, landed)
    local x1, y1 = from:GetCenter()
    local x2, y2 = to:GetCenter()
    if not Moving() or not x1 or not x2 or not from:IsVisible() and not to:IsVisible() then return landed() end
    local f
    for _, other in ipairs(flyers) do
        if not other:IsShown() then f = other break end
    end
    if not f then
        f = CreateFrame("Frame", nil, fx)
        f.shade = Art(f, "BACKGROUND")
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetAllPoints()
        f.icon:AddMaskTexture(Mask(f, f, "spot"))
        f.lit = Art(f, "OVERLAY")
        for _, t in ipairs({ f.shade, f.lit }) do
            t:SetPoint("CENTER")
        end
        Skin(function()
            f.shade:SetTexture(ART .. (T.spot.base or T.slot.base) .. "_s")
            f.lit:SetTexture(ART .. T.spot.lit .. "_s")
            f.icon:SetTexCoord(.07, .93, .07 + (T.spot.crop or 0), .93 - (T.spot.crop or 0))
        end)
        table.insert(flyers, f)
    end
    f.icon:SetTexture(icon)
    f:Show()
    Tween(f, "fly", seconds, function(k)
        local p = curve(k)
        local size = small + (big - small) * p
        local wide = size * T.spot.w / T.spot.h
        f:SetSize(wide, size)
        for _, t in ipairs({ f.shade, f.lit }) do t:SetSize(wide * (1 + BLEED * 2), size * (1 + BLEED * 2)) end
        f:ClearAllPoints()
        f:SetPoint("CENTER", to, "CENTER", (x1 - x2) * (1 - p), (y1 - y2) * (1 - p) + math.sin(math.min(1, math.max(0, p)) * math.pi) * hop)
    end, function()
        f:Hide()
        landed()
    end)
end

local function SpotOf(id)
    for _, b in ipairs(spots) do
        if b.id == id and b:IsShown() then return b end
    end
end

local function PlaySwap(b, old, new)
    if not Moving() then return end
    local out, into = old and bags[old] and SpotOf(old), new and SpotOf(new)
    local moves = T.moves
    b.landing = (b.landing or 0) + 1
    local mine = b.landing
    b.fresh = GetTime() + .9 -- the dark cooldown shape waits until the new picture has landed
    local function Land()
        if b.landing ~= mine then return end
        b.icon:SetAlpha(1)
        moves.land(b)
    end
    if new and (T.fine or T.live) then return Pixel.Change(b, old, new, into) end
    if not new then b.icon:SetAlpha(1) return end -- an emptied slot mustn't stay invisible
    -- when the two worn trinkets trade places, they cross over.
    local across = equipped[Other(b.slot)]
    if db.style ~= "rogue" and not bags[new] and old and Worn(across.slot) == old then
        b.icon:SetAlpha(0)
        local size, over = T.slot.h, b.slot == TOP and -30 or 30
        if db.style == "strike" then
            return Fly(ItemIcon(new), across, b, size, size, .18, function(k) return k * k * k end, over / 2, Land)
        end
        return Fly(ItemIcon(new), across, b, size, size, .4, EaseBoth, over, Land)
    end
    if not into then return Land() end
    b.icon:SetAlpha(0)
    if db.style == "rogue" then
        -- Rogues don't carry it across. It vanishes here and turns up there.
        Puff(into, 6, 34)
        Puff(b, 6, 40)
        if out then Tween(b, "outgoing", .2, function() end, function() Puff(out, 6, 34) end) end
        Tween(b, "vanish", .26, function() end, Land)
    elseif db.style == "strike" then
        local dash = function(k) return k * k * k end
        Fly(ItemIcon(new), into, b, 74, 36, .15, dash, 0, Land)
        if out then Fly(ItemIcon(old), b, out, 36, 74, .16, dash, 0, function() Slash(out, .5, 60, 8, RED, .25) end) end
    else
        local hop = function(k) return k * k * (2.7 * k - 1.7) end
        Fly(ItemIcon(new), into, b, 80, 36, .42, hop, 26, Land)
        if out then
            Fly(ItemIcon(old), b, out, 36, 80, .44, EaseBoth, -14, function()
                Pop(out, .4, function(k) out.scale = .8 + .2 * Spring(k) end)
            end)
        end
    end
end

local function Cascade(rows)
    for i, row in ipairs(rows) do
        row:SetAlpha(0)
        Tween(row, "arrive", .2, function(k) row:SetAlpha(k) end, nil, i * .03)
        if not Moving() then row:SetAlpha(1) end
    end
end

local function AddOpening(window)
    window:HookScript("OnShow", function()
        if T then C_Timer.After(0, WatchWords) end
        Tween(window, "open", .18, function(k) window:SetAlpha(EaseOut(k)) end)
        if window.rows then Cascade(window.rows) end
        Pixel.row = nil -- rows glide only while you watch
    end)
end

---------------------------------------------------------------- tiles

local function KeyLabel(name)
    for key, target in pairs(char.keys) do
        if target == name then
            if Ease.ShortKey(key) then return Ease.ShortKey(key) end
            return (key:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a"):gsub("BUTTON", "M"):gsub("NUMPAD", "N"))
        end
    end
    return ""
end

-- Sizes art that is drawn a little bigger than the tile it belongs to.
local function Around(t, tile)
    t:SetPoint("CENTER")
    tile:HookScript("OnSizeChanged", function(_, w, h) t:SetSize(w * (1 + BLEED * 2), h * (1 + BLEED * 2)) end)
end

local function DressIcon(b, kind)
    b.kind = kind
    b.art = CreateFrame("Frame", nil, b)
    b.art:SetPoint("CENTER")
    b.art:EnableMouse(false)
    b.base = Art(b.art, "BACKGROUND")
    b.icon = b.art:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:AddMaskTexture(Mask(b.art, b.art, kind))
    -- A cooldown drawn as a dark shape that drains away, for styles that use one.
    b.wipe = Art(b.art, "ARTWORK", nil, 2)
    b.wipe:AddMaskTexture(Mask(b.art, b.art, kind))
    b.wipe:Hide()
    -- The class themes dim a cooling trinket, and their bright rim runs down like a clock.
    b.veil = Art(b.art, "ARTWORK", "white", 2)
    b.veil:SetAllPoints()
    b.veil:SetVertexColor(.027, .031, .043)
    b.veil:SetAlpha(.7)
    b.veil:AddMaskTexture(Mask(b.art, b.art, kind))
    b.veil:Hide()
    b.tagBar = Art(b.art, "ARTWORK", "white", 3)
    b.tagBar:AddMaskTexture(Mask(b.art, b.art, kind))
    b.tagBar:SetPoint("BOTTOMLEFT")
    b.tagBar:SetPoint("BOTTOMRIGHT")
    b.tagBar:SetHeight(17)
    b.tagBar:Hide()
    b.rim = Art(b.art, "OVERLAY")
    b.lit = Art(b.art, "OVERLAY", nil, 1)
    b.lit:Hide()
    for _, t in ipairs({ b.base, b.rim, b.lit }) do Around(t, b.art) end
    b.cooldown = CreateFrame("Cooldown", nil, b.art, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints()
    b.cooldown:EnableMouse(false)
    b.cooldown:SetDrawBling(false)
    b.cooldown:SetDrawEdge(false)
    b.cooldown:SetSwipeColor(.06, .03, .045, .74)
    b.cooldown:SetCountdownFont(kind == "slot" and "TrinketDeckCountBig" or "TrinketDeckCount")
    b.over = CreateFrame("Frame", nil, b)
    b.over:SetAllPoints()
    b.over:SetFrameLevel(b.cooldown:GetFrameLevel() + 2)
    b.over:EnableMouse(false)
    b.badge = Art(b.over, "ARTWORK", "e_tab")
    b.badge:SetVertexColor(.8, .1, .19)
    b.badge:SetSize(16, 14)
    b.badge:Hide()
    b.rank = Text(b.over, 10, "label")
    b.key = Text(b.over, 10, "label")
    b.tag = Text(b.over, 9, "bold")
    b.tag:SetShadowOffset(0, 0)
    Skin(function()
        local look = T[kind]
        local small = kind == "spot" and "_s" or "" -- the little ones have their own, smaller pictures
        for part, file in pairs({ base = look.base and look.base .. small or false, rim = look.rim and look.rim .. small or false, lit = look.lit .. small }) do
            b[part]:SetTexture(file and ART .. file or nil)
        end
        local crop = look.crop or 0
        b.icon:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        b.rim:SetVertexColor(unpack(look.tint or { 1, 1, 1 }))
        b.cooldown:SetSwipeTexture(ART .. (T.fine and look.lit or look.mask))
        b.cooldown:ClearAllPoints()
        if T.fine then
            b.cooldown:SetSwipeColor(look.wait[1], look.wait[2], look.wait[3], .95)
            b.cooldown:SetPoint("TOPLEFT", -look.w * BLEED, look.h * BLEED)
            b.cooldown:SetPoint("BOTTOMRIGHT", look.w * BLEED, -look.h * BLEED)
        else
            b.cooldown:SetSwipeColor(.06, .03, .045, .74)
            b.cooldown:SetAllPoints()
        end
        b.cooldown:SetDrawSwipe(not look.wipe)
        b.veil:Hide()
        if look.wipe then b.wipe:SetTexture(ART .. look.wipe) end
        b.wipe:Hide()
        b.rank:ClearAllPoints()
        b.badge:ClearAllPoints()
        b.badge:SetPoint("TOPLEFT", 6, 0)
        if T.badge then
            b.rank:SetPoint("CENTER", b.badge, "CENTER", 0, 0)
        else
            b.rank:SetPoint("TOPLEFT", 4, -1)
        end
        b.key:ClearAllPoints()
        b.keyState = nil
        b.key:SetPoint(kind == "slot" and "BOTTOM" or "TOPRIGHT", kind == "slot" and 0 or -2, kind == "slot" and (T.slot.tag and 18 or 6) or -1)
        if not T.slot.tag then -- no bar behind it, so it needs an outline
            b.tag.flags = "OUTLINE"
            b.tag:SetFont(b.tag.file, b.tag.size, b.tag.flags)
        end
        b.tag:ClearAllPoints()
        b.tag:SetPoint("BOTTOM", T.slot.tag and -5 or 0, T.slot.tag and 1 or 4)
    end)
    b:HookScript("OnEnter", function()
        local size = T[kind].hover or 1.04
        local from = b.hoverSize or 1
        Tween(b, "hover", .22, function(k) b.hoverSize = from + (size - from) * (T == STYLES.float and Spring(k) or EaseOut(k)); Pose(b) end)
        if kind == "spot" and T == STYLES.strike and not b.waiting then
            b.lit:SetVertexColor(RED[1], RED[2], RED[3])
            b.lit:Show()
        end
    end)
    b:HookScript("OnLeave", function()
        local from = b.hoverSize or 1
        Tween(b, "hover", .16, function(k) b.hoverSize = from + (1 - from) * EaseOut(k); Pose(b) end)
        if kind == "spot" and not b.waiting then b.lit:Hide() end
    end)
end

local function Resize(b, w, h)
    b:SetSize(w, h)
    b.w, b.h = w, h
    b.scale, b.flip, b.dx, b.dy, b.hoverSize = 1, 1, 0, 0, 1
    Pose(b)
end

-- The bright outline that marks a lined-up or locked trinket.
local function Light(b, color)
    b.waiting = color ~= nil
    b.lit:SetShown(color ~= nil)
    b.lit:SetAlpha(1)
    if color then b.lit:SetVertexColor(color[1], color[2], color[3]) end
end

-- Notices when a real cooldown starts and ends, so both can be shown off.
local coolEnds = {}
local function Ready(id)
    coolEnds[id] = nil
    for _, b in pairs(equipped) do
        if Worn(b.slot) == id then T.moves.ready(b, b.h) end
    end
    local b = SpotOf(id)
    if b then T.moves.ready(b, b.h) end
end

local function WatchCooldown(b, start, duration)
    local id = b.slot and Worn(b.slot) or b.id
    if not id then return end
    if start and duration and duration > EQUIP_LOCK then
        if b.slot and not coolEnds[id] and GetTime() - start < 1.5 then T.moves.use(b) end
        coolEnds[id] = start + duration
    end
end

local function DrawWipe(b)
    local start, duration = b.coolStart, b.coolLength
    local left = start and (start + duration - GetTime()) / duration or 0
    b.veil:SetShown(T.fine ~= nil and not T.cool and left > 0 and not b.working and not b.changing)
    local since = GetTime() - (b.fresh or 0)
    if not T[b.kind].wipe or left <= 0 or since <= 0 or not b:IsShown() or b.working then
        b.wipe:Hide()
        return
    end
    local w, h = b.art:GetSize()
    left = math.min(1, left, since / .3)
    b.wipe:ClearAllPoints()
    if T == STYLES.strike then
        b.wipe:SetSize(w * 1.4, h)
        b.wipe:SetPoint("RIGHT", b.art, "LEFT", w * (.02 + 1.12 * left), 0)
    else
        b.wipe:SetSize(w, h * 1.15)
        b.wipe:SetPoint("TOP", b.art, "BOTTOM", 0, h * left)
    end
    b.wipe:Show()
end

local function SetCooldown(b, start, duration)
    -- The game may hide timings from add-ons in some fights; never touch those.
    if issecretvalue and (issecretvalue(start) or issecretvalue(duration)) then return end
    WatchCooldown(b, start, duration)
    if start and duration and duration > 1.5 then
        b.cooldown:SetCooldown(start, duration)
        b.coolStart, b.coolLength = start, duration
    else
        b.cooldown:Clear()
        b.coolStart = nil
    end
    DrawWipe(b)
end

-- help opens beside the panel, level with what you point at, so it
-- never covers the trinkets or the window you're using.
function Ease.Tip(owner)
    local home = owner
    while home and home ~= main and home ~= options and home ~= ranks do home = home:GetParent() end
    local left, right = case, case
    for _, window in ipairs({ options, ranks }) do
        if window:IsShown() then
            if (window:GetLeft() or 0) < (left:GetLeft() or 0) then left = window end
            if (window:GetRight() or 0) > (right:GetRight() or 0) then right = window end
        end
    end
    local l, r, x, top = left:GetLeft(), right:GetRight(), (owner:GetCenter()), owner:GetTop()
    if not home or not Fine(l, r, x, top) then return GameTooltip:SetOwner(owner, "ANCHOR_RIGHT") end
    local need, wide = 330, UIParent:GetWidth()
    local fitsLeft, fitsRight = l * db.scale >= need, wide - r * db.scale >= need
    if not fitsLeft and not fitsRight then return GameTooltip:SetOwner(owner, "ANCHOR_RIGHT") end
    local onLeft = fitsLeft and (not fitsRight or x < (l + r) / 2)
    local edge = onLeft and left or right
    Ease.peg = Ease.peg or CreateFrame("Frame", nil, main)
    Ease.peg:SetSize(1, 1)
    Ease.peg:ClearAllPoints()
    Ease.peg:SetPoint(onLeft and "TOPRIGHT" or "TOPLEFT", edge, onLeft and "TOPLEFT" or "TOPRIGHT", onLeft and -8 or 8, top - edge:GetTop())
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint(onLeft and "TOPRIGHT" or "TOPLEFT", Ease.peg, onLeft and "TOPRIGHT" or "TOPLEFT", 0, 0)
end

-- one trinket in the help, with its picture.
function Ease.TipItem(tip, label, id)
    local words = label .. ": " .. (id and "|T" .. ItemIcon(id) .. ":18:18:0:0:64:64:5:59:5:59|t " or "") .. ItemName(id)
    if id and not Owned(id) then tip:AddLine(words .. " (not with you)", 1, .5, .4) else tip:AddLine(words, 1, 1, 1) end
end

-- Help that is open keeps up when a swap lands or a profile is saved.
function Ease.KeepTip()
    if not hovered or not hovered:IsVisible() or Ease.carried or Ease.box and Ease.box:IsShown() then return end
    Ease.Retip(hovered)
end

-- after a click the help says what the next click does.
-- The same for buttons that write their help themselves.
function Ease.Retip(b)
    if hovered ~= b or binding or b.described then return end
    Ease.Tip(b)
    b.help(b, GameTooltip)
    GameTooltip:Show()
end

---------------------------------------------------------------- extras

-- while a trinket's effect runs, its outline burns down like a fuse
-- with the seconds left on it. The dark cooldown only covers it afterwards.
Pixel.glow = { float = { 1, .84, .55 }, rogue = { 1, .47, .3 }, strike = { 1, .85, .16 } }
for key, look in pairs(STYLES) do if look.fine then Pixel.glow[key] = look.slot.wait end end

function Pixel.BuildFuse(b)
    b.fuseTrack = Art(b.art, "OVERLAY", nil, 2)
    Around(b.fuseTrack, b.art)
    b.fuse = Art(b.art, "OVERLAY", nil, 3)
    b.fuseText = Text(b.over, 19, "label")
    b.fuseTrack:Hide()
    b.fuse:Hide()
    b.fuseText:Hide()
    Skin(function()
        local c = Pixel.glow[db.style]
        for _, t in ipairs({ b.fuseTrack, b.fuse }) do
            t:SetTexture(ART .. T.slot.lit)
            t:SetVertexColor(c[1], c[2], c[3])
        end
        b.fuseTrack:SetAlpha(.3)
        b.fuseText:SetTextColor(c[1], c[2], c[3])
        b.fuseText:ClearAllPoints()
        b.fuseText:SetPoint("CENTER", 0, T.slot.tag and 7 or 0)
        b.working = nil
    end)
end

-- Seconds of effect left, and how long it lasts in all.
function Pixel.EffectLeft(b)
    local id = Worn(b.slot)
    if not id or not b.coolStart or b.coolLength <= EQUIP_LOCK then return 0, 0 end
    local whole = KeepTime(id)
    return math.min(whole, b.coolStart + whole - GetTime()), whole
end

function Pixel.Fuse(b)
    local left, whole = 0, 0
    if b.coolStart then left, whole = Pixel.EffectLeft(b) end
    local working = left > 0
    if b.working ~= working then
        b.working = working
        b.fuseTrack:SetShown(working)
        b.fuse:SetShown(working)
        b.fuseText:SetShown(working)
        b.cooldown:SetDrawSwipe(not working and not T.slot.wipe)
        b.cooldown:SetHideCountdownNumbers(working) -- one number at a time
        if not working then b.fuseText:SetText("") end
        DrawWipe(b)
    end
    if not working then return end
    local w, h = b.art:GetSize()
    w, h = w * (1 + BLEED * 2), h * (1 + BLEED * 2)
    -- The outline sits a little inside its picture, so empty edges are skipped.
    local k = .1 + .8 * left / whole
    b.fuse:ClearAllPoints()
    if T == STYLES.strike then
        b.fuse:SetSize(w * k, h)
        b.fuse:SetTexCoord(0, k, 0, 1)
        b.fuse:SetPoint("LEFT", b.art, "CENTER", -w / 2, 0)
    else
        b.fuse:SetSize(w, h * k)
        b.fuse:SetTexCoord(0, 1, 1 - k, 1)
        b.fuse:SetPoint("BOTTOM", b.art, "CENTER", 0, -h / 2)
    end
    -- It throbs through the last three seconds.
    b.fuse:SetAlpha(db.motion and left < 3 and .6 + .4 * math.cos(left * 12) or 1)
    local words = tostring(math.ceil(left))
    if b.fuseText:GetText() ~= words then b.fuseText:SetText(words) end
end

-- a picture that follows the mouse while you drag, and an outline on
-- the place it would land.
function Pixel.BuildDrag()
    local d = CreateFrame("Frame", nil, UIParent)
    Pixel.drag = d
    d:SetFrameStrata("TOOLTIP")
    d:EnableMouse(false)
    d.pic = CreateFrame("Frame", nil, d)
    d.pic:EnableMouse(false)
    d.shade = Art(d.pic, "BACKGROUND")
    d.icon = d.pic:CreateTexture(nil, "ARTWORK")
    d.icon:SetAllPoints()
    d.icon:AddMaskTexture(Mask(d.pic, d.pic, "spot"))
    d.lit = Art(d.pic, "OVERLAY")
    Around(d.shade, d.pic)
    Around(d.lit, d.pic)
    d.aim = Art(d, "OVERLAY", nil, 2)
    d.line = Art(d, "OVERLAY", "white", 3)
    d.line:SetHeight(3)
    Skin(function()
        local c, crop = Pixel.glow[db.style], T.spot.crop or 0
        d.shade:SetTexture(ART .. (T.spot.base or T.slot.base) .. "_s")
        d.lit:SetTexture(ART .. T.spot.lit .. "_s")
        d.icon:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        d.line:SetVertexColor(c[1], c[2], c[3])
    end)
    d:Hide()
    d:SetScript("OnUpdate", function()
        if not d.from or not d.from:IsVisible() then return Pixel.Drop(true) end
        if d.homing then return end
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then return Pixel.Drop(true) end
        local x, y = GetCursorPosition()
        local s = d:GetEffectiveScale()
        d.pic:ClearAllPoints()
        d.pic:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
        Pixel.Aim(d.find())
    end)
end

-- target: the tile or row under the mouse. how: "no" if it can't go there,
-- "above" or "below" for a row, or nil.
function Pixel.Aim(target, how)
    local d = Pixel.drag
    if d.target == target and d.how == how then return end
    d.target, d.how = target, how
    local row = how == "above" or how == "below"
    d.aim:SetShown(target ~= nil and not row)
    d.line:SetShown(target ~= nil and row)
    if not target then return end
    if row then
        local at = how == "above" and "TOP" or "BOTTOM"
        d.line:ClearAllPoints()
        d.line:SetPoint("LEFT", target, at .. "LEFT", 4, 0)
        d.line:SetPoint("RIGHT", target, at .. "RIGHT", -4, 0)
        return
    end
    local c = how == "no" and { 1, .25, .2 } or Pixel.glow[db.style]
    d.aim:SetTexture(ART .. T[target.kind].lit)
    d.aim:SetVertexColor(c[1], c[2], c[3])
    d.aim:ClearAllPoints()
    d.aim:SetPoint("CENTER", target, "CENTER", 0, 0)
    d.aim:SetSize(target.w * (1 + BLEED * 2), target.h * (1 + BLEED * 2))
    if how == "no" then Pixel.Refuse(target.slot) end
end

function Pixel.Lift(from, id, find)
    local d = Pixel.drag
    d.from, d.find, d.homing, d.target, d.how = from, find, false, nil, nil
    Ease.carried = { id = id, kind = from.kind } -- so the slot under it shows the preview
    d:SetScale(db.scale)
    d.icon:SetTexture(ItemIcon(id))
    d.aim:Hide()
    d.line:Hide()
    d.lit:SetVertexColor(1, 1, 1)
    from:SetAlpha(.35)
    d:Show()
    GameTooltip:Hide()
    Tween(d, "lift", .16, function(k)
        k = 1 + .2 * EaseOut(k)
        d.pic:SetSize(T.spot.w * k, T.spot.h * k)
    end)
end

-- Landed says it found a place. If not, the picture glides back home.
function Pixel.Drop(landed)
    local d = Pixel.drag
    Ease.carried = nil
    if not d.from then return d:Hide() end
    local from = d.from
    from:SetAlpha(1)
    d.aim:Hide()
    d.line:Hide()
    local x1, y1 = d.pic:GetCenter()
    local x2, y2 = from:GetCenter()
    if landed or not x1 or not x2 or not Moving() then
        d.from = nil
        return d:Hide()
    end
    d.homing = true
    Tween(d, "home", .18, function(k)
        if not d.homing then return end
        k = 1 - EaseOut(k)
        d.pic:ClearAllPoints()
        d.pic:SetPoint("CENTER", from, "CENTER", (x1 - x2) * k, (y1 - y2) * k)
    end, function()
        if d.homing then d.homing, d.from = false, nil; d:Hide() end
    end)
end

-- A locked slot shakes its padlock at you.
function Pixel.Refuse(slot)
    local lock = equipped[slot] and equipped[slot].lock
    if not lock then return end
    Tween(lock, "refuse", .4, function(k)
        lock.art:ClearAllPoints()
        lock.art:SetPoint("CENTER", math.sin(k * math.pi * 6) * 4 * (1 - k), 0)
    end)
end

-- rows of the ranked list glide to their new places.
function Pixel.PlaceRow(row, shift)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 22, -72 - (row.index - 1) * 26 + shift)
end

function Pixel.Glide()
    local before, now = Pixel.row, {}
    for i, id in ipairs(HZ.List()) do now[id] = i end
    Pixel.row = now
    if not before then return end -- the window has only just opened
    for id, i in pairs(now) do
        local was, row = before[id], ranks.rows[i]
        if was ~= i and row then
            local from = was and (i - was) * 26 or -20
            -- The one that jumped, or is new, lights up. The rest just make room.
            local lit = not was or Pixel.moved == id
            if lit then
                if not row.flash then
                    row.flash = Art(row, "BORDER")
                    row.flash:SetAllPoints()
                    Skin(function()
                        row.flash:SetTexture(ART .. T.button.file)
                        Slice(row.flash, T.button.margin, T.button.flat)
                        row.flash:SetVertexColor(unpack(Pixel.glow[db.style]))
                        row.flash:SetAlpha(0)
                    end)
                end
                Tween(row, "flash", .6, function(k) row.flash:SetAlpha(.55 * (1 - k)) end)
            end
            local level = ranks:GetFrameLevel() + 1
            row:SetFrameLevel(level + (lit and 10 or 0)) -- the one that jumped passes over the rest
            Tween(row, "glide", T == STYLES.strike and .14 or T == STYLES.float and .45 or .24, function(k)
                Pixel.PlaceRow(row, from * (1 - (T == STYLES.float and Spring(k) or EaseOut(k))))
            end, function() row:SetFrameLevel(level) end)
        end
    end
    Pixel.moved = nil
end

-- saving a pair sends both pictures into its button, so you see which
-- two it kept and where they went.
function Pixel.Saved(index)
    local b = setButtons[index]
    if not b or not Moving() then return end
    local set, last = char.sets[index], nil
    for _, slot in ipairs({ TOP, BOTTOM }) do if set[slot] then last = slot end end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if set[slot] then
            Fly(ItemIcon(set[slot]), equipped[slot], b, 14, T.slot.h * .8, slot == TOP and .3 or .38, EaseBoth, 18, function()
                if slot ~= last then return end
                local c = Pixel.glow[db.style]
                if T == STYLES.strike then Slash(b, 0, 130, 14, c, .34)
                elseif T == STYLES.rogue then Splash(b, 12, 90)
                else Ring(b, 20, 84, c, .5) end
            end)
        end
    end
end

local function Help(b, build)
    b.help = build
    b:HookScript("OnEnter", function(self)
        hovered = self
        Ease.Tip(self)
        if binding then
            GameTooltip:SetText("Press a key for this button")
            GameTooltip:AddLine("Right-click clears it. Esc finishes.", .58, .93, .68, true)
        else
            build(self, GameTooltip)
        end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function(self)
        if hovered == self then hovered = nil end
        self.described = false
        GameTooltip:Hide()
    end)
end

local function Hint(tip, text) tip:AddLine(text, .58, .93, .68, true) end

-- Item descriptions only ever open on a right-click. A second one, or moving
-- the mouse away, puts them away again.
local function Describe(owner, id)
    if not id then return end
    if owner.described then
        owner.described = false
        return GameTooltip:Hide()
    end
    owner.described = true
    Ease.Tip(owner)
    local home = bags[id]
    if sim then
        GameTooltip:SetItemByID(id)
        if sim.sample and sim.sample[id] then Hint(GameTooltip, "A sample for the demo. You don't own it.") end
    elseif owner.slot then
        GameTooltip:SetInventoryItem("player", owner.slot)
    elseif home then
        GameTooltip:SetBagItem(home.bag, home.slot)
    elseif Worn(TOP) == id or Worn(BOTTOM) == id then
        GameTooltip:SetInventoryItem("player", Worn(TOP) == id and TOP or BOTTOM)
    else
        GameTooltip:SetItemByID(id)
    end
    GameTooltip:Show()
end

---------------------------------------------------------------- the demo

do -- keeps these names out of the file's 200
-- Real trinkets, so the pictures are real. The names are only for the first
-- moments, before the game has loaded them.
local SAMPLES = {
    { 11122, "Carrot on a Stick" }, { 2820, "Nifty Stopwatch" }, { 11819, "Second Wind" }, { 1404, "Tidal Charm" },
    { 13213, "Smolderweb's Eye" }, { 11811, "Smoking Heart of the Mountain" },
    { 4381, "Minor Recombobulator" },
    { 744, "Thunderbrew's Boot Flask" }, { 10418, "Glimmering Mithril Insignia" },
}
local PRACTICE_SIZE, PRACTICE_COOL = 8, 40

local function Find(list, id)
    for i, other in ipairs(list) do if other == id then return i end end
end

-- Using a worn trinket only starts a pretend cooldown.
local function SimUse(slot)
    local id = Worn(slot)
    if not id then return end
    if select(2, CooldownOf(id)) > 0 then return Say(ItemName(id) .. " isn't ready yet.", GOLD) end
    sim.cool[id] = { GetTime(), PRACTICE_COOL }
    Say("You used " .. ItemName(id) .. ".", TEAL)
    Refresh()
    Ease.BossHit()
end

-- Swaps in the pretend bags: straight away, and never through the game.
local function SimPutOn()
    local done = {}
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = queue[slot]
        if id then
            local home = Worn(Other(slot)) ~= id and Find(sim.bag, id)
            local old = sim.worn[slot]
            sim.worn[slot] = id
            if not home then sim.worn[Other(slot)] = old
            elseif old then sim.bag[home] = old
            else table.remove(sim.bag, home) end
            table.insert(done, slot)
        end
    end
    Scan()
    for _, slot in ipairs(done) do
        if queue[slot] and Worn(slot) == queue[slot] then FinishSlot(slot) end
    end
end

-- Forget what was lined up and timed, so neither world leaks into the other.
local function ClearTimings()
    ClearQueue()
    wipe(hold); wipe(cooldowns); wipe(coolEnds)
    tries, rankRetryAt = 0, 0
    HZ.NoteWorn()
    if not InCombatLockdown() then
        for _, b in pairs(equipped) do b:SetAttribute("type1", not sim and "macro" or nil) end
    end
    for _, b in pairs(equipped) do b.shownId = nil end -- changing worlds isn't a swap
    Scan()
    RefreshOptions()
end

EndPractice = function(why)
    if not sim then return Ease.HideTour() end -- the last card may still be up
    Ease.EndRename(false)
    Ease.HideTour()
    options:Hide()
    ranks:Hide()
    local kept, held, hidden = sim.kept, sim.held, sim.hidden
    if sim.gather then gathering, gatherSteps = true, 0 end
    HZ.rode = sim.rode -- what your real mount was doing before
    char, sim = sim.char, nil
    -- Names and settings go back to how you had them.
    for i = 1, 6 do SET_NAMES[i] = char.names[i] or Ease.PAIR_NAMES[i] end
    ClearTimings()
    for slot, was in pairs(held) do if Worn(slot) == was.id then hold[slot] = was end end -- still your pick
    local sized = db.scale ~= kept.scale
    for key, value in pairs(kept) do if key ~= "style" then db[key] = value end end
    if sized then ApplyLayout() end
    Ease.Fold(db.mini)
    if not db.motion then StopMotion() end
    if db.style ~= kept.style then ApplyStyle(kept.style) else Ease.Fade() end
    Say(why or "Demo over. Your own trinkets are back.", TEAL)
    Refresh()
    Go()
    -- You went into stealth meanwhile, and only the demo noticed.
    if why ~= "" and not hidden and IsStealthed() and char.stealthSet then WearSet(char.stealthSet, true) end
end

StartPractice = function()
    if sim then return EndPractice() end
    if InFight() then return Say("The demo has to wait until you're out of combat.", GOLD) end
    if binding then SetBinding(false) end
    if HasQueue() then return Say("A swap is still going on. Try again in a moment.", GOLD) end
    local mine = { fight = false, worn = {}, bag = {}, cool = {}, names = {}, char = char, held = CopyTable(hold), hidden = IsStealthed(), gather = gathering, rode = HZ.rode,
        kept = { scale = db.scale, ground = db.ground, style = db.style, sound = db.sound, motion = db.motion, locked = db.locked, mini = db.mini == true }, PutOn = SimPutOn, Use = SimUse }
    -- Your own trinkets first, then samples until there's enough to play with.
    Scan()
    local all = {}
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if Worn(slot) and not Find(all, Worn(slot)) then table.insert(all, Worn(slot)) end
    end
    for _, id in ipairs(order) do
        if not Find(all, id) then table.insert(all, id) end
    end
    for _, sample in ipairs(SAMPLES) do
        mine.names[sample[1]] = sample[2]
        if #all < PRACTICE_SIZE and not Find(all, sample[1]) then
            table.insert(all, sample[1])
            mine.sample = mine.sample or {}
            mine.sample[sample[1]] = true
        end
    end
    for i, id in ipairs(all) do
        if i <= 2 then mine.worn[TOP + i - 1] = id else table.insert(mine.bag, id) end
    end
    -- The two it saves for riding: the carrot if it's a spare, and the last one.
    local carrot = Find(all, 11122)
    mine.ride = { carrot and carrot > 2 and carrot < #all and 11122 or all[#all - 1], all[#all] }
    local sets = {}
    for i, first in ipairs({ 3, 1, 5, 4, 2 }) do
        sets[i] = char.sets[i] or { [TOP] = all[first], [BOTTOM] = all[first + 1] }
    end
    mine.fresh = { worn = CopyTable(mine.worn), bag = CopyTable(mine.bag), order = all, sets = sets }
    char = { order = CopyTable(all), rank = {}, sets = CopyTable(sets), keys = char.keys, keyItem = char.keyItem, names = CopyTable(char.names),
        lock = {}, keep = {}, rankSlots = "both", ranked = false }
    char.names[6], SET_NAMES[6] = nil, nil
    sim = mine
    HZ.rode = false
    gathering = false
    ClearTimings()

    options:Hide()
    ranks:Hide()
    db.toured = true
    Ease.Fold(false)
    Ease.Tour(mine)
    Refresh()
end

-- The demo: you play it. It starts at once: what's where, making a profile, having
-- it go on when you mount, then Ranked. Steps wait for you to click. If you don't,
-- the hand shows you. Every step is
-- { part, words, what to point at, what to do there, seconds to look at it }, and
-- start: what happens first. yours: your turn, and it returns the test for "done".
-- after: the words once it's done. wait: seconds before the hand helps.
local PARTS = {
    { "The panel", "What's where" },
    { "Profiles", "Save two under one name" },
    { "Mounting", "Two that go on when you ride" },
    { "Ranked", "Your best, by themselves" },
}
local caption, pointer, beacon, dim, card
local Play = {} -- keeps the helpers out of the file's 200 names

function Play.RowOf(name)
    return function()
        for _, b in ipairs(options.rows) do if b.title == name then return b end end
    end
end

-- The boss: a health bar that drains while you fight and jumps when you use a trinket.
function Play.Health(to, seconds, done)
    local boss = caption.boss
    local from = boss.hp
    Tween(boss, "hp", seconds, function(k)
        boss.hp = from + (to - from) * k
        boss.fill:SetWidth(math.max(.5, boss.hp * boss.wide))
        boss.left:SetText(boss.hp > 0 and math.ceil(boss.hp * 100) .. "%" or "Down")
    end, done)
end
function Play.Drain() Play.Health(math.min(caption.boss.hp, .12), 30 * caption.boss.hp) end
function Play.Fight(on)
    sim.fight = on
    Tween(dim, "mood", on and .5 or .9, function(k)
        k = on and k or 1 - k
        dim.art:SetVertexColor(.2 * k, .01 * k, .015 * k)
    end)
    if on then Refresh() else LeftCombat() end
end
function Play.BossStart()
    local boss = caption.boss
    boss.hp = 1
    boss.trail:SetWidth(boss.wide)
    boss.trail.at = 1
    boss:Show()
    Tween(boss, "come", .4, function(k) boss:SetAlpha(EaseOut(k)) end)
    Play.Fight(true)
    Play.Drain()
end
-- The pale bit behind the bar shows how big the hit was, then catches up.
function Play.Trail()
    local boss = caption.boss
    local from = boss.trail.at
    Tween(boss, "trail", .7, function(k)
        boss.trail.at = from + (boss.hp - from) * k
        boss.trail:SetWidth(math.max(.5, boss.trail.at * boss.wide))
    end, nil, .35)
end
function Ease.BossHit()
    local boss = caption and caption.boss
    if not sim or not boss or not boss:IsShown() then return end
    local mine = sim
    boss.trail.at = boss.hp
    boss.trail:SetWidth(math.max(.5, boss.hp * boss.wide))
    Tween(boss, "flash", .5, function(k) boss.flash:SetAlpha(.8 * (1 - k)) end)
    Play.Health(math.max(.1, boss.hp - .3), .25, function()
        if sim ~= mine or not sim.fight then return end
        Play.Trail()
        Tween(boss, "next", .1, function() end, function() if sim == mine and sim.fight then Play.Drain() end end)
    end)
end
function Play.BossDown()
    local mine = sim
    Play.Health(0, .7)
    Play.Trail()
    C_Timer.After(.8, function() if sim == mine and sim.fight then Play.Fight(false) end end)
end

-- A pretend ride: a horse on a thin line, and the real mount rule does the rest.
function Play.Mount(on)
    local road, mine = caption.road, sim
    sim.riding = on
    caption.boss:Hide()
    road.label:SetText(on and "Mounted" or "On foot")
    road.horse:SetDesaturated(not on)
    if on then
        road:Show()
        Tween(road, "come", .3, function(k) road:SetAlpha(k) end)
        local function Trot() Tween(road, "trot", 6, function(k) road.horse:SetPoint("LEFT", 196 * k, 0) end) end
        Trot()
    else
        Tween(road, "trot", .2, function() end)
    end
    C_Timer.After(.5, function() if sim == mine and mine.riding == on then HZ.Ride() end end)
end

-- Every part starts from the same trinkets, so you can play them in any order.
-- The last two parts use the profile you made, or one just like it.
function Play.Tidy(part)
    local made, called = char.sets[6], char.names[6]
    Ease.EndRename(false)
    options:Hide()
    ranks:Hide()
    if caption then caption.boss:Hide(); caption.road:Hide() end
    sim.fight, sim.riding, HZ.rode, char.walk = false, false, false, nil
    dim.art:SetVertexColor(0, 0, 0)
    if char.ranked then SetRanked(false) end
    ClearQueue()
    wipe(hold)
    local new, kept = sim.fresh, sim.kept
    sim.worn, sim.bag, sim.cool = CopyTable(new.worn), CopyTable(new.bag), {}
    char.order, char.sets, char.rank, char.lock, char.keep = CopyTable(new.order), CopyTable(new.sets), {}, {}, {}
    char.names, char.before, char.stealthSet, char.mountSet, char.afterSet, char.rankSlots = CopyTable(sim.char.names), nil, nil, nil, nil, "both"
    char.names[6], char.sets[6] = nil, nil
    Scan()
    if (part or 1) > 2 then
        if not made or not (made[TOP] and made[BOTTOM]) or Ease.PairOn(made) then made = { [TOP] = sim.ride[1], [BOTTOM] = sim.ride[2] } end
        char.sets[6], char.names[6] = made, called and called ~= "Profile 6" and called or "Riding"
        if part > 3 then char.mountSet = 6 end
    end
    for i = 1, 6 do SET_NAMES[i] = char.names[i] or Ease.PAIR_NAMES[i] end
    ClearTimings()
    if db.scale ~= kept.scale then db.scale = kept.scale; ApplyLayout() end
    db.ground = kept.ground
    if db.style ~= kept.style then ApplyStyle(kept.style) else Ease.Fade() end
    Go()
end
function Play.AddNext()
    if ranks.adds[1].id then AddRank(ranks.adds[1].id); RanksChanged() end
end
function Play.Ranks(n) return function() return function() return #char.rank >= n end end end
function Play.AddSpot() return ranks.adds[1] end
function Play.SpotAt(i) return function() return spots[i] end end
function Play.Changes(slot)
    return function()
        local was = Worn(slot)
        return function() return Worn(slot) ~= was end
    end
end
function Play.Best() return Worn(TOP) == char.rank[1] and TOP or BOTTOM end
function Play.Ride(n)
    return function()
        for _, b in ipairs(spots) do if b:IsShown() and b.id == sim.ride[n] then return b end end
        return spots[n + 2]
    end
end
function Play.Type(word)
    return function()
        local mine = sim
        if not (Ease.box and Ease.box:IsShown() and Ease.box.pretend) then Ease.Rename(6, true) end
        for i = 0, #word do
            C_Timer.After(.3 + i * .16, function() if sim == mine and Ease.box:IsShown() then Ease.box:SetText(word:sub(1, i)) end end)
        end
        C_Timer.After(.9 + #word * .16, function() if sim == mine then Ease.EndRename(true) end end)
    end
end
function Play.Called() return SET_NAMES[6] or "Riding" end

local TOUR = {
    { "The panel", "The two you're wearing are at the top, your spares are below. This is a demo, so nothing you own is touched.", function() return equipped[TOP] end, nil, 4 },
    { "The panel", "Click a spare to put it on.", Play.SpotAt(3), function() Pick(spots[3].id, TOP) end, 3, yours = Play.Changes(TOP), wait = 4,
        after = "On it goes. In a fight it waits, and goes on as soon as the fight ends." },

    { "Profiles", "A profile is two trinkets under one name. Let's make one for riding. Click the first.", Play.Ride(1), function() Pick(Play.Ride(1)().id, TOP) end, .6, yours = Play.Changes(TOP) },
    { "Profiles", "Hold Shift and click the second. Shift puts it in the bottom slot.", Play.Ride(2), function() Pick(Play.Ride(2)().id, BOTTOM) end, .6, yours = Play.Changes(BOTTOM) },
    { "Profiles", "Now click Add profile. It saves the two you're wearing.", function() return setButtons[6] end, function() Ease.AddProfile(true) end, .3,
        yours = function() return function() return SET_NAMES[6] ~= nil end end },
    { "Profiles", "Type a name, like Riding, and press Enter.", function() return setButtons[6] end, Play.Type("Riding"), 3.5,
        yours = function() return function() return not Ease.box or not Ease.box:IsShown() end end,
        wait = function() return Ease.box and Ease.box.pretend and .5 or 15 end, -- time to type it yourself
        after = "That's a profile. One click puts both on, and another click goes back." },

    { "Mounting", function() return Play.Called() .. " can go on by itself whenever you mount. Click the gear." end, function() return main.gear end,
        function() if not options:IsShown() then Ease.ToggleOptions() end end, .6, yours = function() return function() return options:IsShown() end end },
    { "Mounting", function() return "Click the row \"When I mount, wear\" until it says " .. Play.Called() .. "." end, Play.RowOf("When I mount, wear"), function() char.mountSet = 6; RefreshOptions() end, 2.2,
        yours = function() return function() return char.mountSet == 6 end end, after = "That's all there is to set." },
    { "Mounting", function() return "You mount up, and " .. Play.Called() .. " goes on." end, nil, nil, 4, start = function() char.mountSet = 6; options:Hide(); Play.Mount(true) end },
    { "Mounting", "You get off, and the two from before go back on.", nil, nil, 4.5, start = function() Play.Mount(false) end },

    { "Ranked", "Ranked keeps your best trinkets on for you. Click Set order.", function() return main.order end, function() Ease.OpenRanks() end, .6,
        yours = function() return function() return ranks:IsShown() end end },
    { "Ranked", "Click your three best, best one first.", Play.AddSpot, Play.AddNext, .3, yours = Play.Ranks(1) },
    { "Ranked", "Click your three best, best one first. Two more.", Play.AddSpot, Play.AddNext, .3, yours = Play.Ranks(2), wait = 3 },
    { "Ranked", "Click your three best, best one first. One more.", Play.AddSpot, Play.AddNext, .6, yours = Play.Ranks(3), wait = 3 },
    { "Ranked", "Now switch Ranked on.", function() return ranks.power end, function() SetRanked(true); RefreshRanks() end, 3,
        yours = function() return function() return char.ranked end end, after = "Your two best are on, and they stay on." },
    { "Ranked", "On each row, Keep on sets how long a trinket stays after you use it, and Lock pins it to its slot.", function() return ranks.rows[1].keep end, nil, 4 },
    { "Ranked", "Auto ranking sorts them for you: most damage first, for the dungeon you're in. Your own order is kept.", function() return ranks.auto end, nil, 4 },
    { "Ranked", "A fight! Click your best trinket to use it.", function() return equipped[Play.Best()] end, function() sim.Use(Play.Best()) end, 5,
        start = function() ranks:Hide(); Play.BossStart() end,
        yours = function() local id = char.rank[1]; return function() return sim.cool[id] ~= nil end end,
        after = "When its effect ends, your next best one lines up by itself." },
    { "Ranked", "The fight ends, and the swap happens. Your best comes back when it's ready again.", nil, Play.BossDown, 5 },
    { "Ranked", function() return "It works with your mount too. You mount up, and " .. Play.Called() .. " goes on." end, nil, nil, 4, start = function() char.mountSet = 6; Play.Mount(true) end },
    { "Ranked", "You get off, and Ranked takes over again. That's everything.", nil, nil, 5, start = function() Play.Mount(false) end },
}
-- Where each part starts, and how many steps it has.
for i, step in ipairs(TOUR) do
    for n, part in ipairs(PARTS) do
        if part[1] == step[1] then
            part.first, part.steps = part.first or i, (part.steps or 0) + 1
            step.part, step.nth = n, part.steps
        end
    end
end

function Play.Accent() return T.fine and T.slot.wait or T.colors.gold end
function Play.PlainButton(parent, width, words, onClick)
    local b = Ease.SmallButton(parent, nil, width, 20, "light")
    b.label:ClearAllPoints()
    b.label:SetPoint("CENTER")
    b.label:SetText(words)
    b:SetScript("OnClick", function() Click(false); onClick() end)
    return b
end
function Play.Window(name, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    Panel(f)
    f:Hide()
    return f
end

function Play.BuildTour()
    -- The world goes dark, so the panel is all there is. Clicks still pass through.
    dim = CreateFrame("Frame", nil, UIParent)
    dim:SetFrameStrata("LOW")
    dim:SetAllPoints(UIParent)
    dim:EnableMouse(false)
    dim.art = dim:CreateTexture(nil, "BACKGROUND")
    dim.art:SetTexture(ART .. "white")
    dim.art:SetAllPoints()
    dim.art:SetVertexColor(0, 0, 0)
    dim:Hide()

    caption = Play.Window("TrinketDeckTour", 338, 136)
    caption.band:SetHeight(19) -- Strike's red bar ends above the first line of words
    caption.title = Text(caption, 12, "bold")
    caption.title:SetPoint("TOPLEFT", 24, -14)
    caption.count = Text(caption, 10, "window")
    caption.count:SetPoint("TOPRIGHT", -24, -15)
    caption.words = Text(caption, 11, "window")
    caption.words:SetPoint("TOPLEFT", 24, -33)
    caption.words:SetPoint("TOPRIGHT", -24, -33)
    caption.words:SetWordWrap(true)
    caption.words:SetMaxLines(3)
    caption.words:SetJustifyH("LEFT")
    caption.words:SetJustifyV("TOP")
    caption.words.lines = 3

    local boss = CreateFrame("Frame", nil, caption)
    caption.boss = boss
    boss:SetPoint("TOPLEFT", 24, -79)
    boss:SetSize(290, 16)
    boss.wide, boss.hp = 268, 1
    boss.skull = boss:CreateTexture(nil, "ARTWORK")
    boss.skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    boss.skull:SetSize(16, 16)
    boss.skull:SetPoint("LEFT")
    for i, name in ipairs({ "back", "trail", "fill", "flash" }) do
        local t = boss:CreateTexture(nil, i == 1 and "BACKGROUND" or "BORDER", nil, i)
        t:SetTexture(ART .. "white")
        t:SetHeight(14)
        t:SetPoint("LEFT", 21, 0)
        t:SetWidth(boss.wide)
        boss[name] = t
    end
    boss.back:SetVertexColor(0, 0, 0, .7)
    boss.trail:SetVertexColor(.95, .82, .62)
    boss.fill:SetVertexColor(.6, .1, .12)
    boss.flash:SetVertexColor(1, .9, .8)
    boss.flash:SetBlendMode("ADD")
    boss.flash:SetAlpha(0)
    boss.name = Text(boss, 9, "label")
    boss.name:SetPoint("LEFT", 27, 0)
    boss.name:SetText("Old Grimtusk")
    boss.left = Text(boss, 9, "label")
    boss.left:SetPoint("RIGHT", -6, 0)

    -- The ride, in the boss's place.
    local road = CreateFrame("Frame", nil, caption)
    caption.road = road
    road:SetPoint("TOPLEFT", 24, -79)
    road:SetSize(290, 16)
    road.line = road:CreateTexture(nil, "BORDER")
    road.line:SetTexture(ART .. "white")
    road.line:SetSize(214, 1)
    road.line:SetPoint("BOTTOMLEFT")
    road.line:SetAlpha(.45)
    road.horse = road:CreateTexture(nil, "ARTWORK")
    road.horse:SetTexture("Interface\\Icons\\Ability_Mount_RidingHorse")
    road.horse:SetTexCoord(.08, .92, .08, .92)
    road.horse:SetSize(16, 16)
    road.horse:SetPoint("LEFT")
    road.label = Text(road, 10, "label")
    road.label:SetPoint("RIGHT", -2, 0)
    road:Hide()

    -- Four little bars, one for each part, filling as you go.
    caption.bars = {}
    for i = 1, #PARTS do
        local back, fill = caption:CreateTexture(nil, "ARTWORK"), caption:CreateTexture(nil, "ARTWORK", nil, 1)
        for _, t in ipairs({ back, fill }) do
            t:SetTexture(ART .. "white")
            t:SetSize(22, 3)
            t:SetPoint("BOTTOMLEFT", 24 + (i - 1) * 26, 24)
        end
        back:SetVertexColor(1, 1, 1, .16)
        caption.bars[i] = fill
    end
    caption.next = Play.PlainButton(caption, 48, "Next", function() Ease.TourNext() end)
    caption.next:SetPoint("BOTTOMRIGHT", -127, 15)
    caption.parts = Play.PlainButton(caption, 48, "Parts", function() Ease.Card(true) end)
    caption.parts:SetPoint("BOTTOMRIGHT", -75, 15)
    caption.stop = Play.PlainButton(caption, 48, "Stop", function() EndPractice() end)
    caption.stop:SetPoint("BOTTOMRIGHT", -23, 15)

    -- The menu at the start, and the choice at the end.
    card = Play.Window("TrinketDeckCard", 338, 243)
    card.title = Text(card, 14, "bold")
    card.title:SetPoint("TOPLEFT", 24, -17)
    card.words = Text(card, 11, "window")
    card.words:SetPoint("TOPLEFT", 24, -42)
    card.words:SetPoint("TOPRIGHT", -24, -42)
    card.words:SetWordWrap(true)
    card.words:SetMaxLines(2)
    card.words:SetJustifyH("LEFT")
    card.words:SetJustifyV("TOP")
    card.words.lines = 2
    card.rows = {}
    for i = 1, 4 do
        local b = Ease.SmallButton(card, "TrinketDeckCardRow" .. i, 290, 26)
        b:SetPoint("TOPLEFT", 24, -83 - (i - 1) * 29)
        b.label:SetPoint("LEFT", 10, 0)
        b.note = Text(b, 10, "window")
        b.note:SetPoint("RIGHT", -10, 0)
        b:SetScript("OnClick", function() Click(true); b.go() end)
        card.rows[i] = b
    end
    card.play = Play.PlainButton(card, 90, "Play it all", function() sim.only = nil; Ease.TourStep(sim, 1) end)
    card.play:SetPoint("BOTTOMLEFT", 24, 15)
    card.stop = Play.PlainButton(card, 76, "Not now", function() if sim then EndPractice() else Ease.HideTour() end end)
    card.stop:SetPoint("BOTTOMRIGHT", -23, 15)

    pointer = CreateFrame("Frame", nil, UIParent)
    pointer:SetFrameStrata("TOOLTIP")
    pointer:SetSize(26, 26)
    pointer:EnableMouse(false)
    pointer.art = Art(pointer, "OVERLAY", "F_hand")
    pointer.art:SetAllPoints()
    pointer.ring = Art(pointer, "ARTWORK", "ring64")
    pointer.ring:SetPoint("CENTER", pointer, "TOPLEFT", 3, -2)
    pointer.ring:SetAlpha(0)
    pointer:Hide()

    -- The glow on whatever is yours to click: rings for a trinket, a lit edge for a button.
    beacon = CreateFrame("Frame", nil, UIParent)
    beacon:SetFrameStrata("TOOLTIP")
    beacon:EnableMouse(false)
    beacon.rings = { Art(beacon, "ARTWORK", "ring64"), Art(beacon, "ARTWORK", "ring64") }
    beacon.glow = Art(beacon, "BACKGROUND", "F_mote")
    beacon.glow:SetBlendMode("ADD")
    beacon.glow:SetPoint("CENTER")
    for _, t in ipairs(beacon.rings) do t:SetPoint("CENTER") end
    beacon.plate = Art(beacon, "ARTWORK")
    beacon.plate:SetAllPoints()
    beacon.plate:SetBlendMode("ADD")
    beacon:Hide()

    Skin(function()
        local c = Play.Accent()
        caption.title:SetTextColor(unpack(c))
        card.title:SetTextColor(unpack(c))
        for _, f in ipairs({ caption.words, card.words }) do f:SetTextColor(unpack(IVORY)) end
        caption.count:SetTextColor(unpack(GREY))
        for _, b in ipairs(card.rows) do b.note:SetTextColor(unpack(GREY)) end
        caption.road.line:SetVertexColor(unpack(c))
        caption.road.label:SetTextColor(unpack(c))
        for _, t in ipairs(caption.bars) do t:SetVertexColor(unpack(c)) end
        for _, t in ipairs(beacon.rings) do t:SetVertexColor(unpack(c)) end
        beacon.glow:SetVertexColor(unpack(c))
        beacon.plate:SetTexture(ART .. T.button.file)
        Slice(beacon.plate, T.button.margin, T.button.flat)
        beacon.plate:SetVertexColor(unpack(c))
    end)
end

function Play.Beacon(target)
    beacon.on = target
    if not target or not target:IsVisible() then return beacon:Hide() end
    local w, h = target:GetSize()
    local wide = w > h * 1.6
    beacon:SetScale(db.scale)
    beacon:ClearAllPoints()
    beacon:SetPoint("CENTER", target, "CENTER")
    beacon:SetSize(w + 6, h + 6)
    beacon.plate:SetShown(wide)
    for _, t in ipairs(beacon.rings) do t:SetShown(not wide) end
    beacon.glow:SetShown(not wide)
    beacon.glow:SetSize(h * 2.3, h * 2.3)
    beacon:Show()
    local function Beat()
        Tween(beacon, "beat", 1.5, function(k)
            beacon.plate:SetAlpha(.2 + .3 * math.sin(k * math.pi))
            beacon.glow:SetAlpha(.2 + .22 * math.sin(k * math.pi))
            for i, t in ipairs(beacon.rings) do
                local f = (k + i / 2) % 1
                t:SetSize(h * (1.15 + .55 * f), h * (1.15 + .55 * f))
                t:SetAlpha(Moving() and .9 * math.sin(f * math.pi) or i == 1 and .9 or 0)
            end
        end, function() if beacon.on == target and beacon:IsShown() and Moving() then Beat() end end)
    end
    Beat()
end

function Ease.HideTour()
    if not caption then return end
    caption:Hide()
    caption.boss:Hide()
    caption.road:Hide()
    card:Hide()
    pointer:Hide()
    Play.Beacon(nil)
    if dim:IsShown() then
        local from = dim:GetAlpha()
        Tween(dim, "dark", .3, function(k) dim:SetAlpha(from * (1 - k)) end, function() dim:Hide() end)
    end
end

function Play.PointAt(target, act)
    local x, y = target:GetCenter()
    if not x or not target:IsVisible() then
        pointer:Hide()
        return act and act()
    end
    -- Its place is kept in its own scale, so a new size must not throw it across the screen.
    local grown = (pointer.scale or db.scale) / db.scale
    if pointer.x then pointer.x, pointer.y = pointer.x * grown, pointer.y * grown end
    pointer.scale = db.scale
    pointer:SetScale(db.scale)
    if not pointer:IsShown() then pointer.x, pointer.y = x + 60, y - 60 end
    local fromX, fromY, mine = pointer.x, pointer.y, sim
    pointer:Show()
    Tween(pointer, "go", .75, function(k)
        k = EaseBoth(k)
        pointer.x, pointer.y = fromX + (x - fromX) * k, fromY + (y - fromY) * k
        pointer:ClearAllPoints()
        pointer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pointer.x, pointer.y)
    end, function()
        if sim ~= mine then return end
        if not act then return end
        Tween(pointer, "press", .5, function(k)
            pointer.ring:SetSize(8 + 34 * EaseOut(k), 8 + 34 * EaseOut(k))
            pointer.ring:SetAlpha(1 - k)
        end)
        act()
        if pointer.scale ~= db.scale and target:IsVisible() then -- the panel changed size: stay on the target
            pointer.scale = db.scale
            pointer:SetScale(db.scale)
            pointer.x, pointer.y = target:GetCenter()
            pointer:ClearAllPoints()
            pointer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pointer.x, pointer.y)
        end
    end)
end

-- Above the panel, or below it when there's no room.
function Play.Place(f, beside)
    f:SetScale(db.scale)
    f:ClearAllPoints()
    local top, room = case:GetTop(), UIParent:GetTop()
    -- It's a little wider than the panel, so it leans away from the window beside it.
    local lean = not beside and 0 or ((main:GetRight() or 0) + beside:GetWidth() + 6) * db.scale > UIParent:GetWidth() and 10 or -10
    if top and room and (top + f:GetHeight() + 42) * db.scale > room then
        f:SetPoint("TOP", case, "BOTTOM", lean, -30)
    else
        f:SetPoint("BOTTOM", case, "TOP", lean, 42)
    end
    f:Show()
end

-- menu: pick a part, from the Parts button. Otherwise the end: your own trinkets are back, so what's first?
function Ease.Card(menu)
    if menu then
        sim.turn, sim.at = (sim.turn or 0) + 1, nil
        Play.Tidy()
    end
    caption:Hide()
    pointer:Hide()
    Play.Beacon(nil)
    card.title:SetText(menu and "How Trinket Helper works" or "You're ready")
    card.words:SetText(menu and "Everything here is pretend. Pick a part, or play it all from the start."
        or "Your own trinkets are back. What would you like to do first?")
    local rows = {}
    for i, part in ipairs(PARTS) do
        rows[i] = { part[1], menu and sim.seen[i] and "Played" or part[2], function() sim.only = i; Ease.TourStep(sim, part.first) end }
    end
    if not menu then
        rows = {
            { "Set my order", "Rank your own trinkets", function() Ease.HideTour(); Ease.OpenRanks() end },
            { "When I mount", "And other settings", function() Ease.HideTour(); if not options:IsShown() then Ease.ToggleOptions() end end },
            { "Set keys", "Swap without the mouse", function() Ease.HideTour(); SetBinding(true) end },
            { "Play again", "Any part you like", function() StartPractice() end },
        }
    end
    for i, row in ipairs(rows) do
        card.rows[i].label:SetText(row[1])
        card.rows[i].note:SetText(row[2])
        card.rows[i].go = row[3]
    end
    card.play:SetShown(menu == true)
    card.stop.label:SetText(menu and "Not now" or "Done")
    Play.Place(card)
    Tween(card, "come", .35, function(k) card:SetAlpha(EaseOut(k)) end)
end

function Play.Cheer(target)
    if not target or not target:IsVisible() then return end
    local size = math.min(80, select(2, target:GetSize()))
    Ring(target, size, size * 1.9, Play.Accent(), .7)
    Motes(target, 9, Play.Accent())
end

function Ease.TourStep(mine, at)
    if sim ~= mine then return end
    local step = TOUR[at]
    if mine.at and (not step or TOUR[mine.at].part ~= step.part) then mine.seen[TOUR[mine.at].part] = true end
    if not step then
        if mine.only and not (mine.seen[1] and mine.seen[2] and mine.seen[3]) then return Ease.Card(true) end
        EndPractice()
        return Ease.Card()
    end
    if mine.only and step.part ~= mine.only then
        if not (mine.seen[1] and mine.seen[2] and mine.seen[3] and mine.seen[4]) then return Ease.Card(true) end
        EndPractice()
        return Ease.Card()
    end
    -- A new part starts from a clean panel.
    if not mine.at or TOUR[mine.at].part ~= step.part then Play.Tidy(step.part) end
    mine.at, mine.turn = at, (mine.turn or 0) + 1
    local turn = mine.turn
    local function Now() return sim == mine and mine.turn == turn end
    card:Hide()
    caption.at, caption.part = at, step[1]
    caption.count:SetText(step.nth .. " of " .. PARTS[step.part].steps)
    caption.title:SetText(step.yours and "Your turn" or step[1])
    caption.words:SetText(type(step[2]) == "function" and step[2]() or step[2])
    for i, bar in ipairs(caption.bars) do
        bar:SetShown(i <= step.part)
        bar:SetWidth(i < step.part and 22 or 22 * step.nth / PARTS[step.part].steps)
    end
    if step.start then step.start() end
    Play.Place(caption, step[1] == "Ranked" and ranks or options)
    Tween(caption.words, "come", .3, function(k) caption.words:SetAlpha(k) end)

    -- What the step does, once, whether you, the hand or Next sets it off.
    mine.act = function()
        mine.act = nil
        if step[4] then step[4]() end
    end
    local function Act() if Now() and mine.act then mine.act() end end
    local function Leave() if Now() then Ease.TourStep(mine, at + 1) end end
    local target = step[3] and step[3]()
    if not step.yours then
        Play.Beacon(nil)
        if target then Play.PointAt(target, step[4] and Act) else pointer:Hide(); Act() end
        return C_Timer.After(step[5], Leave)
    end
    local done, helped = step.yours(), false
    Play.Beacon(target)
    if target then Play.PointAt(target) end
    local function Look()
        if not Now() then return end
        if not done() then return C_Timer.After(.1, Look) end
        mine.act = nil
        pointer:Hide()
        Play.Beacon(nil)
        if step.after then
            caption.title:SetText(helped and step[1] or "Nice!")
            caption.words:SetText(step.after)
            Tween(caption.words, "come", .3, function(k) caption.words:SetAlpha(k) end)
        end
        if not helped then Play.Cheer(target) end
        C_Timer.After(step[5], Leave)
    end
    Look()
    C_Timer.After(type(step.wait) == "function" and step.wait() or step.wait or 5, function()
        if not Now() or not mine.act then return end
        helped = true
        if target then Play.PointAt(target, Act) else Act() end
        C_Timer.After(step[5] + 3, function() if Now() and not done() then Leave() end end) -- never stuck
    end)
end

-- Next: whatever this step was about to do happens now.
function Ease.TourNext()
    local mine = sim
    if not mine or not mine.at then return end
    if mine.act then mine.act() end
    Ease.EndRename(true)
    if sim == mine then Ease.TourStep(mine, mine.at + 1) end
end

function Ease.Tour(mine)
    if not caption then Play.BuildTour() end
    mine.seen = {}
    dim:Show()
    Tween(dim, "dark", .5, function(k) dim:SetAlpha(.62 * k) end)
    Ease.TourStep(mine, 1)
end
end

---------------------------------------------------------------- keys

local function BindKey(target, key)
    for old, name in pairs(char.keys) do
        if name == target:GetName() then char.keys[old], char.keyItem[old] = nil, nil end
    end
    if key then
        local replaced, mine = GetBindingAction(key), _G[char.keys[key] or ""]
        mine = mine and (mine.pair and SET_NAMES[mine.pair] or mine.slot and "the " .. SLOT_NAME[mine.slot] .. " slot" or mine.kind and ItemName(mine.id) or "another button")
        char.keys[key] = target:GetName()
        char.keyItem[key] = target.kind == "spot" and target.id or nil
        if mine then
            Say(key .. " set. It was on " .. mine .. ".", GOLD)
        elseif replaced and replaced ~= "" then
            Say(key .. " set. It replaces: " .. (GetBindingName(replaced) or replaced), GOLD)
        else
            Say(key .. " set.", TEAL)
        end
    else
        Say("Key cleared.")
    end
    ApplyKeys()
    Refresh()
end

ApplyKeys = function()
    if InCombatLockdown() then keysPending = true return end
    keysPending = false
    ClearOverrideBindings(main)
    for key, name in pairs(char.keys) do
        if _G[name] then SetOverrideBindingClick(main, false, key, name, name:find("^TrinketDeckSpot") and "TopSlot" or "LeftButton") end
    end
end

local function WithModifiers(key)
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return key
end

SetBinding = function(on)
    if on then EndPractice() end
    if on and db.mini then Ease.Fold(false) end -- the buttons to point at
    if on and InCombatLockdown() then return Say("Keys can't be changed in combat.", GOLD) end
    binding = on
    -- While choosing keys, the old ones are off so they can be pressed again.
    if on then ClearOverrideBindings(main) else ApplyKeys() end
    if not InCombatLockdown() then
        for _, b in pairs(equipped) do b:SetAttribute("type1", not on and "macro" or nil) end
    end
    keyCatcher:SetShown(on)
    Say(on and "Point at a button and press a key. Esc when done." or "Keys saved.", GOLD)
    RefreshOptions()
end

-- True when the click was used for choosing keys, so it shouldn't do its normal job.
local function BindingClick(self, button)
    if not binding then return false end
    if button == "RightButton" then
        BindKey(self, nil)
    elseif button ~= "LeftButton" then
        BindKey(self, WithModifiers((button:gsub("MiddleButton", "BUTTON3"):gsub("^Button", "BUTTON"))))
    end
    return true
end

---------------------------------------------------------------- building

-- point at a spare or a pair and the worn slots show it, see-through,
-- where a click would put it. Hold Shift and it moves to the bottom slot.
function Ease.BuildAim(b)
    b.aim = b.art:CreateTexture(nil, "ARTWORK", nil, 1)
    b.aim:SetAllPoints()
    b.aim:AddMaskTexture(Mask(b.art, b.art, "slot"))
    b.aimLit = Art(b.art, "OVERLAY", nil, 2)
    Around(b.aimLit, b.art)
    b.aim:Hide()
    b.aimLit:Hide()
    Skin(function()
        local crop = T.slot.crop or 0
        b.aim:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        b.aimLit:SetTexture(ART .. T.slot.lit)
        b.aimLit:SetVertexColor(T.slot.wait[1], T.slot.wait[2], T.slot.wait[3])
    end)
end

function Ease.ClickText()
    local top, bottom = Locked(TOP), Locked(BOTTOM)
    return top and bottom and "Both slots are locked." or top and "Click: bottom slot.  Top is locked."
        or bottom and "Click: top slot.  Bottom is locked." or "Click: top slot.  Shift-click: bottom."
end

-- With one slot locked there is only one place a click can mean.
function Ease.SlotFor(id, slot)
    if Locked(slot) and not Locked(Other(slot)) and not LockedSlot(id) then return Other(slot) end
    return slot
end

function Ease.Aims()
    if binding then return end
    local id, slot
    if Ease.carried then
        id = Ease.carried.id
        for s, worn in pairs(equipped) do if worn:IsMouseOver() then slot = s end end
        if Ease.carried.kind ~= "spot" or not slot then return end
    elseif hovered and hovered.kind == "spot" then
        id = hovered.id
        slot = Ease.SlotFor(id, IsShiftKeyDown() and BOTTOM or TOP)
    elseif hovered and hovered.pair and char.sets[hovered.pair] then
        local set, back = char.sets[hovered.pair], Ease.PairBack(hovered.pair)
        if back and char.ranked or Ease.PairWaiting(set) then return end
        set = back or set
        local a, b = Owned(set[TOP]) and set[TOP], Owned(set[BOTTOM]) and set[BOTTOM]
        return not Locked(TOP) and LockedSlot(a) ~= BOTTOM and a, not Locked(BOTTOM) and LockedSlot(b) ~= TOP and b
    end
    if not id or not slot or Locked(slot) or LockedSlot(id) then return end
    if Worn(slot) == id or queue[slot] == id then return end
    -- The other slot's trinket would trade places.
    local other = Worn(Other(slot)) == id and not bags[id] and Worn(slot) or nil
    if slot == TOP then return id, other end
    return other, id
end

function Ease.Watch()
    local a, b = Ease.Aims()
    for slot, id in pairs({ [TOP] = a or false, [BOTTOM] = b or false }) do
        local worn = equipped[slot]
        if id == Worn(slot) or id == queue[slot] then id = false end
        if worn.aimed ~= id then
            worn.aimed = id
            if id then
                worn.aim:SetTexture(ItemIcon(id))
                Tween(worn, "aim", .16, function(k) worn.aim:SetAlpha(.72 * EaseOut(k)); worn.aimLit:SetAlpha(EaseOut(k)) end)
            end
            worn.aim:SetShown(id and true or false)
            worn.aimLit:SetShown(id and true or false)
        end
    end
    -- the window rejoins the panel once the mouse has left it.
    if Ease.pinned and not options:IsMouseOver() then Ease.Unpin() end
end

-- the help on a spare says what is true right now.
function Ease.SpotTip(tip, id)
    local slot = Worn(TOP) == id and TOP or Worn(BOTTOM) == id and BOTTOM
    if slot then tip:AddLine("On now, " .. SLOT_NAME[slot] .. " slot", 1, 1, 1) end
    local lined = queue[TOP] == id and not auto[TOP] and TOP or queue[BOTTOM] == id and not auto[BOTTOM] and BOTTOM
    if lined then
        Hint(tip, "Lined up for the " .. SLOT_NAME[lined] .. " slot.  " .. (Ease.SlotFor(id, TOP) == lined and "Click: cancel" or "Shift-click: cancel.  Click: top slot instead"))
    elseif LockedSlot(id) then
        Hint(tip, "Locked in place. Click its padlock to unlock")
    elseif Locked(TOP) and Locked(BOTTOM) then
        Hint(tip, "Both slots are locked. Click a padlock to free one")
    elseif Locked(TOP) or Locked(BOTTOM) then
        Hint(tip, "Click: " .. SLOT_NAME[Locked(TOP) and BOTTOM or TOP] .. " slot (the other is locked)")
    elseif slot and not bags[id] and not queue[slot] then
        Hint(tip, slot == TOP and "Shift-click: bottom slot" or "Click: top slot")
    else
        Hint(tip, "Click: top slot.  Shift-click: bottom slot")
    end
end

function Make.Equipped(slot)
    local b = CreateFrame("Button", slot == TOP and "TrinketDeckTop" or "TrinketDeckBottom", main,
        "SecureActionButtonTemplate")
    b.slot = slot
    DressIcon(b, "slot")
    Ease.BuildAim(b)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "/use " .. slot)

    -- A small picture of the trinket that goes on next.
    b.next = CreateFrame("Button", nil, b.over)
    b.next.art = CreateFrame("Frame", nil, b.next)
    b.next.art:SetPoint("CENTER")
    b.next.shade = Art(b.next.art, "BACKGROUND")
    b.next.icon = b.next.art:CreateTexture(nil, "ARTWORK")
    b.next.icon:SetAllPoints()
    b.next.icon:AddMaskTexture(Mask(b.next.art, b.next.art, "slot"))
    b.next.lit = Art(b.next.art, "OVERLAY")
    Around(b.next.shade, b.next.art)
    Around(b.next.lit, b.next.art)
    b.next:Hide()
    Skin(function()
        local n = T.slot.next
        b.next.shade:SetTexture(ART .. T.slot.base .. "_s")
        b.next.lit:SetTexture(ART .. (T == STYLES.strike and "e_cell" or T.slot.lit) .. "_s")
        local lit = T == STYLES.strike and WHITE or T.slot.wait
        b.next.lit:SetVertexColor(lit[1], lit[2], lit[3])
        local crop = T.slot.crop or 0
        b.next.icon:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        b.next:SetSize(n[1], n[2])
        b.next.w, b.next.h, b.next.scale, b.next.dx, b.next.dy = n[1], n[2], 1, 0, 0
        Pose(b.next)
        b.next:ClearAllPoints()
        local inner = T.fine and slot == BOTTOM
        local corner = inner and "BOTTOMLEFT" or (T.fine or T == STYLES.rogue) and "BOTTOMRIGHT" or "TOPRIGHT"
        b.next:SetPoint(corner, inner and -n[3] or n[3], n[4])
    end)
    Pixel.BuildFuse(b)
    Pixel.BuildFine(b)
    b:HookScript("PostClick", function(self, button, down)
        if down or BindingClick(self, button) then return end
        if button == "RightButton" then Describe(self, Worn(slot))
        elseif sim then sim.Use(slot) end
    end)
    Help(b, function(_, tip)
        tip:SetText(Worn(slot) and ItemName(Worn(slot)) or "Empty " .. SLOT_NAME[slot] .. " trinket slot")
        if queue[slot] then tip:AddLine("Next: " .. ItemName(queue[slot]), 1, 1, 1) end
        if Worn(slot) then Hint(tip, "Click: use it.  Right-click: description") end
    end)

    -- Clicking the small picture calls that swap off.
    b.next:RegisterForClicks("AnyUp")
    b.next:SetScript("OnClick", function(self, button)
        if button == "RightButton" then return Describe(self, queue[slot]) end
        if queue[slot] == Locked(slot) then
            return Say("The " .. SLOT_NAME[slot] .. " slot is locked. Click its padlock to unlock.", GOLD)
        elseif auto[slot] and char.ranked then
            return Say("Ranked swap picked this one. Turn Ranked off to stop it.", GOLD)
        end
        ClearSlot(slot)
        hold[slot] = nil
        Say("Swap cancelled.")
        Click(false)
        GameTooltip:Hide()
        RankStep()
        Refresh()
    end)
    b.next:SetScript("OnEnter", function(self)
        Ease.Tip(self)
        GameTooltip:SetText("Next: " .. ItemName(queue[slot]))
        Hint(GameTooltip, queue[slot] == Locked(slot) and "Locked in this slot, so it goes back on.  Right-click: description"
            or auto[slot] and char.ranked and "Picked by ranked swap.  Right-click: description"
            or "Click: cancel this swap.  Right-click: description")
        GameTooltip:Show()
    end)
    b.next:SetScript("OnLeave", function(self) self.described = false; GameTooltip:Hide() end)

    -- And clicking "Held" gives the slot back to the ranking.
    b.held = CreateFrame("Button", nil, b.over)
    b.held:SetSize(44, 17)
    b.held:SetPoint("CENTER", b.tag, "CENTER", 0, 0)
    b.held:Hide()
    b.held:SetScript("OnClick", function()
        hold[slot] = nil
        Say("Ranked swap is choosing this slot again.", TEAL)
        Click(true)
        GameTooltip:Hide()
        RankStep()
        Refresh()
    end)
    b.held:SetScript("OnEnter", function(self)
        Ease.Tip(self)
        GameTooltip:SetText("Held")
        Hint(GameTooltip, "You picked this by hand, so it stays until you use it. Click: let ranked swap choose again")
        GameTooltip:Show()
    end)
    b.held:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- The padlock is an ordinary button on top, so it works in combat too.
    local lock = CreateFrame("Button", nil, b)
    b.lock = lock
    lock:SetSize(20, 20)
    lock:SetFrameLevel(b.over:GetFrameLevel() + 2)
    lock.art = Art(lock, "ARTWORK", "lockoff32")
    lock.art:SetPoint("CENTER")
    lock.art:SetSize(20, 20)
    Skin(function()
        lock:ClearAllPoints()
        local mirror = T.fine and slot == BOTTOM
        lock:SetPoint(mirror and T.slot.lock[1]:gsub("LEFT", "RIGHT") or T.slot.lock[1], mirror and -T.slot.lock[2] or T.slot.lock[2], T.slot.lock[3])
    end)
    lock:RegisterForClicks("AnyUp")
    lock:SetScript("OnClick", function() ToggleLock(slot); Ease.Reread(lock) end)
    lock:SetScript("OnEnter", function(self)
        lock.art:SetSize(23, 23)
        Ease.Tip(self)
        GameTooltip:SetText(Locked(slot) and "Locked" or "Unlocked")
        Hint(GameTooltip, Locked(slot) and "Click: unlock, so this trinket can be swapped again"
            or "Click: keep this trinket in this slot, no matter the ranking or profile")
        GameTooltip:Show()
    end)
    lock:SetScript("OnLeave", function() lock.art:SetSize(20, 20); GameTooltip:Hide() end)
    equipped[slot] = b
end

local function SpotUnderMouse()
    for _, b in ipairs(spots) do
        if b:IsShown() and b:IsMouseOver() then return b end
    end
end

function Make.Spot(index)
    local b = CreateFrame("Button", "TrinketDeckSpot" .. index, bench)
    DressIcon(b, "spot")
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if button == "RightButton" then return Describe(self, self.id) end
        Pick(self.id, Ease.SlotFor(self.id, button == "LeftButton" and IsShiftKeyDown() and BOTTOM or TOP))
        Ease.Retip(self)
    end)
    b:SetScript("OnDragStart", function(self)
        self.lifted = self.id -- the row can shift under the mouse meanwhile
        Pixel.Lift(self, self.id, function()
            for slot, worn in pairs(equipped) do
                if worn:IsMouseOver() then return worn, (Locked(slot) or LockedSlot(self.lifted)) and "no" or nil end
            end
            local spot = SpotUnderMouse()
            return spot ~= self and spot or nil
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        Pixel.Drop(equipped[TOP]:IsMouseOver() or equipped[BOTTOM]:IsMouseOver() or SpotUnderMouse() ~= nil)
        -- Dropped on a worn trinket, it takes that slot. On another spare, they trade places.
        for slot, worn in pairs(equipped) do
            if worn:IsMouseOver() then return Pick(self.lifted, slot) end
        end
        local target = SpotUnderMouse()
        if not target or target == self then return end
        local from, to
        for i, id in ipairs(char.order) do
            if id == self.lifted then from = i elseif id == target.id then to = i end
        end
        if from and to then
            char.order[from], char.order[to] = char.order[to], char.order[from]
            Scan()
            Refresh()
        end
    end)
    Help(b, function(self, tip)
        tip:SetText(ItemName(self.id))
        Ease.SpotTip(tip, self.id)
        Hint(tip, "Drag: onto a slot, or to a new place here.  Right-click: description")
    end)
    b:Hide()
    spots[index] = b
end

local function SmallButton(parent, name, width, height, tone, size)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(width, height)
    Boxes[b] = 3
    b.back = Art(b, "BACKGROUND")
    b.back:SetAllPoints()
    b.shine = Art(b, "HIGHLIGHT")
    b.shine:SetAllPoints()
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 1, 1, .16)
    b.label = Text(b, size or 11, name and "bold" or "window")
    b.label:SetPoint("LEFT", 8, 0)
    b.tone = tone or "normal"
    Skin(function()
        for _, t in ipairs({ b.back, b.shine }) do
            t:SetTexture(ART .. T.button.file)
            Slice(t, T.button.margin, T.button.flat)
        end
        Tone(b)
    end)
    b:SetScript("OnMouseDown", function() b.back:SetAlpha(.55) end)
    b:SetScript("OnMouseUp", function() b.back:SetAlpha(1) end)
    b:RegisterForClicks("AnyUp")
    return b
end

Ease.SmallButton, Ease.Panel, Ease.Text = SmallButton, Panel, Text

-- An on/off switch whose knob slides across.
local function Switch(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.track = Art(f, "ARTWORK")
    f.track:SetAllPoints()
    f.knob = Art(f, "OVERLAY")
    f.at = 0
    local function Place()
        local look = T.switch
        local reach = look.w - (look.track == "d_slot" and 16 or look.kw - (look.flat and 0 or 1))
        f.knob:ClearAllPoints()
        f.knob:SetPoint("CENTER", (f.at - .5) * reach, 0)
        local a, b = look.off, look.on
        f.track:SetVertexColor(a[1] + (b[1] - a[1]) * f.at, a[2] + (b[2] - a[2]) * f.at, a[3] + (b[3] - a[3]) * f.at)
        f.knob:SetVertexColor(unpack(f.at > .5 and look.knobOn or look.knobOff))
    end
    Skin(function()
        local look = T.switch
        f:SetSize(look.w, look.h)
        f.track:SetTexture(ART .. look.track)
        Slice(f.track, look.margin, look.flat)
        f.knob:SetTexture(ART .. look.knob)
        f.knob:SetSize(look.kw, look.kh)
        Place()
    end)
    f.Set = function(on)
        on = on and true or false
        if f.on == on then return end
        local first = f.on == nil
        f.on = on
        local from, to = f.at, on and 1 or 0
        if first then f.at = to return Place() end
        Tween(f, "slide", .18, function(k) f.at = from + (to - from) * EaseBoth(k); Place() end)
    end
    return f
end

-- One setting: its name on the left, and a switch or its current value on the right.
local function SettingRow(parent, width, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Boxes[b] = 5
    b:RegisterForClicks("AnyUp")
    b.back = Art(b, "BACKGROUND")
    b.back:SetAllPoints()
    b.shine = Art(b, "HIGHLIGHT")
    b.shine:SetAllPoints()
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 1, 1, .09)
    b.name = Text(b, 11, "window")
    b.name:SetPoint("LEFT", 11, 0)
    Skin(function()
        for _, t in ipairs({ b.back, b.shine }) do
            t:SetTexture(ART .. T.row.file)
            Slice(t, T.row.margin, T.row.flat)
        end
        b.back:SetVertexColor(unpack(T.row.color))
        b.name:SetTextColor(unpack(IVORY))
    end)
    return b
end

-- The X in a window's top corner.
local function CloseButton(window, onClose)
    local b = CreateFrame("Button", nil, window)
    window.close = b
    b:SetSize(22, 22)
    b:SetPoint("CENTER", window, "TOPRIGHT", -32, -25)
    b.mark = Art(b, "ARTWORK", "cross")
    b.mark:SetPoint("CENTER")
    b.mark:SetSize(17, 17)
    b.mark:SetAlpha(.75)
    b:SetScript("OnEnter", function(self)
        self.mark:SetSize(20, 20)
        self.mark:SetAlpha(1)
        if T ~= STYLES.strike then self.mark:SetVertexColor(1, .45, .4) end
        Ease.Tip(self)
        GameTooltip:SetText("Close")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.mark:SetSize(17, 17)
        self.mark:SetAlpha(.75)
        self.mark:SetVertexColor(1, 1, 1)
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", function() Click(false); onClose() end)
end

function Make.Set(index)
    local b = SmallButton(main, "TrinketDeckSet" .. index, 98, 21)
    b:SetFrameLevel(main:GetFrameLevel() + 16)
    b.key = Text(b, 8, "label")
    b.key:SetPoint("LEFT", 5, 0)
    -- The pencil: give this profile your own name.
    local pen = CreateFrame("Button", nil, b)
    b.pen = pen
    pen:SetSize(16, 21)
    pen:SetPoint("RIGHT", -1, 0)
    pen.art = Art(pen, "ARTWORK", "F_pen_s")
    pen.art:SetSize(9, 9)
    pen.art:SetPoint("CENTER")
    pen.art:SetAlpha(.45)
    pen:SetScript("OnEnter", function(self)
        self.art:SetAlpha(1)
        Ease.Tip(self)
        GameTooltip:SetText("Rename")
        Hint(GameTooltip, index > 5 and "Click: type a new name. Leave it empty and press Enter to remove this profile" or "Click: type a new name. Leave it empty and press Enter to get the first one back")
        GameTooltip:Show()
    end)
    pen:SetScript("OnLeave", function(self) self.art:SetAlpha(.45); GameTooltip:Hide() end)
    pen:SetScript("OnClick", function() Ease.Rename(index) end)
    -- Shown under the pair you're wearing, in the style that has no buttons.
    b.under = Art(b, "ARTWORK", "white")
    b.under:SetHeight(2)
    b.under:SetPoint("BOTTOM", 0, 0)
    Skin(function()
        local look = T.sets
        b.bare = T == STYLES.float
        b.w, b.fitState = look.w, nil
        b:SetSize(look.w, look.h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", look[index][1], look[index][2])
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        for _, t in ipairs({ b.back, b.shine }) do
            if look.file then
                t:SetTexture(ART .. look.file)
                if look.margin then Slice(t, look.margin) else t:ClearTextureSlice() end
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT")
                t:SetPoint("BOTTOMRIGHT", look.extra or 0, -(look.extra or 0))
            else
                t:ClearAllPoints()
                t:SetAllPoints()
            end
            t:SetShown(not b.bare)
        end
        Tone(b)
    end)
    b.width = 0
    b.pair = index
    b:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if not SET_NAMES[index] then return Ease.AddProfile() end
        if button == "LeftButton" then
            WearSet(index)
            Ease.Retip(self)
        elseif button == "RightButton" and IsControlKeyDown() then
            Ease.Rename(index)
        elseif button == "RightButton" then
            if char.sets[index] and not IsShiftKeyDown() then
                Say("Hold Shift and right-click to save over " .. SET_NAMES[index] .. ".", GOLD)
            else
                SaveSet(index)
                Ease.Retip(self)
            end
        end
    end)
    Help(b, function(_, tip)
        if not SET_NAMES[index] then
            tip:SetText("Add a profile")
            return Hint(tip, "Click: save the two trinkets you're wearing under a new name")
        end
        tip:SetText(SET_NAMES[index])
        local set = char.sets[index]
        if set then
            -- pictures, what's missing, and what a click does right now
            for _, slot in ipairs({ TOP, BOTTOM }) do Ease.TipItem(tip, slot == TOP and "Top" or "Bottom", set[slot]) end
            local back = Ease.PairBack(index)
            if Ease.PairWaiting(set) then
                Hint(tip, "Left-click: call this swap off")
            elseif back and char.ranked then
                Hint(tip, "It's on. Left-click: let ranked swap choose again")
            elseif back then
                Hint(tip, "It's on. Left-click: put back what you wore before:")
                for _, slot in ipairs({ TOP, BOTTOM }) do
                    if back[slot] and back[slot] ~= Worn(slot) then Ease.TipItem(tip, slot == TOP and "Top" or "Bottom", back[slot]) end
                end
            elseif Ease.PairOn(set) then
                Hint(tip, "It's on.")
            else
                Hint(tip, "Click: put both on (waits if you're in combat). Click again to go back")
            end
            Hint(tip, "Shift + right-click: save what you're wearing over it")
        else
            Hint(tip, "Right-click: save the two trinkets you're wearing now")
        end
        Hint(tip, "Pencil: rename")
    end)
    setButtons[index] = b
end

-- pairs can carry your own names. The box opens right on the button.
Ease.PAIR_NAMES = { unpack(SET_NAMES) }
-- A name and its key share the button, smaller if they must.
function Ease.FitPair(b)
    local f, key = b.label, b.key
    local keyed = (key:GetText() or "") ~= "" -- the game gives nil, not "", for no words
    local state = (f:GetText() or "") .. "/" .. (key:GetText() or "") .. "/" .. db.style
    if b.fitState == state then return end
    b.fitState = state
    -- The name stays centred, with the key on its left and the pencil on its right.
    local left = keyed and key:GetUnboundedStringWidth() + 8 or 0
    local size, room, shift = f.size, b.w - 2 * math.max(15, left), 0
    f:SetFont(f.file, size, f.flags)
    -- A long key: the name keeps its size and moves over, between the key and the pencil.
    if left > 15 and f:GetUnboundedStringWidth() > room then room, shift = b.w - left - 15, (left - 15) / 2 end
    f:ClearAllPoints()
    f:SetPoint("CENTER", shift, 0)
    while size > 7 and f:GetUnboundedStringWidth() > room do
        size = size - 1
        f:SetFont(f.file, size, f.flags)
    end
end
function Ease.EndRename(keep)
    local box = Ease.box
    if not box or not box:IsShown() then return end
    local i, fresh = box.index, box.fresh
    box.fresh = nil
    box:Hide()
    box:ClearFocus()
    if keep and not fresh and SET_NAMES[i] and box:GetText() == SET_NAMES[i] then
        Say("The name stays " .. SET_NAMES[i] .. ".")
    elseif keep then
        local name = (box:GetText() or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
        -- Very wide letters: only as many as fit on a button and in the settings.
        local f = setButtons[i].label
        f:SetFont(f.file, 8, f.flags)
        while name ~= "" do
            f:SetText(name)
            if f:GetUnboundedStringWidth() <= 50 then break end
            name = name:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        end
        setButtons[i].fitState = nil
        char.names = char.names or {}
        char.names[i] = name ~= "" and name or nil
        SET_NAMES[i] = char.names[i] or Ease.PAIR_NAMES[i]
        if not SET_NAMES[i] then -- only an added one can go away
            char.sets[i] = nil
            for key, name in pairs(char.keys) do -- the demo shares your real keys
                if not sim and name == setButtons[i]:GetName() then char.keys[key] = nil end
            end
            ApplyKeys()
            if char.stealthSet == i then char.stealthSet = nil end
            if char.mountSet == i then char.mountSet = nil end
            if char.afterSet == i then char.afterSet = nil end
        end
        Say(name ~= "" and "Renamed to " .. name .. "." or SET_NAMES[i] and "Back to its first name, " .. SET_NAMES[i] .. "." or "Profile removed.", TEAL)
        Click(true)
        RefreshOptions()
    end
    if fresh and not keep then char.names[i], SET_NAMES[i], char.sets[i] = nil, nil, nil end
    setButtons[i].label:Show()
    setButtons[i].key:Show()
    setButtons[i].pen:Show()
    Refresh()
end
-- Closed by a click elsewhere or a fight, not by Enter: a box you had only just
-- emptied keeps the old name, or a surprise attack would delete the profile.
function Ease.LeaveRename()
    local box = Ease.box
    if not box or not box:IsShown() then return end
    if not (box:GetText() or ""):find("[^%s|]") then box:SetText(SET_NAMES[box.index] or "") end
    Ease.EndRename(true)
end
-- shown: the demo does it, so the keyboard stays yours
function Ease.AddProfile(shown)
    if InCombatLockdown() then return Say("Profiles can't be added in combat.", GOLD) end
    char.names = char.names or {}
    char.names[6], SET_NAMES[6] = "Profile 6", "Profile 6"
    char.sets[6] = (Worn(TOP) or Worn(BOTTOM)) and { [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) } or nil
    Refresh()
    Ease.Rename(6, shown)
    Ease.box.fresh = true
end
-- shown: only typing along in the demo, so your keyboard stays yours
function Ease.Rename(index, shown)
    if InCombatLockdown() then return Say("Profiles can't be renamed in combat.", GOLD) end
    Ease.LeaveRename()
    local box = Ease.box
    if not box then
        box = CreateFrame("EditBox", nil, main)
        Ease.box = box
        box:Hide()
        box:SetAutoFocus(false)
        box:SetMaxLetters(12)
        box.back = Art(box, "BACKGROUND", "white")
        box.back:SetAllPoints()
        box.under = Art(box, "ARTWORK", "white")
        box.under:SetHeight(2)
        box.under:SetPoint("BOTTOMLEFT")
        box.under:SetPoint("BOTTOMRIGHT")
        box:SetScript("OnEnterPressed", function() Ease.EndRename(true) end)
        box:SetScript("OnEscapePressed", function() Ease.EndRename(false) end)
        box:SetScript("OnEditFocusLost", Ease.LeaveRename)
        box:SetScript("OnHide", function() Ease.EndRename(false) end)
        -- The game leaves the keyboard with the box, so you couldn't even walk away.
        box:RegisterEvent("GLOBAL_MOUSE_DOWN")
        box:SetScript("OnEvent", function()
            if box:IsShown() and not box.pretend and not box:IsMouseOver() then Ease.LeaveRename() end
        end)
    end
    local b = setButtons[index]
    box.index, box.pretend = index, shown
    box:SetFont(b.label.file, b.label.size, "")
    box:SetTextColor(IVORY[1], IVORY[2], IVORY[3])
    box:SetJustifyH("CENTER")
    box.back:SetVertexColor(.07, .07, .08)
    local line = T.tone.on[1]
    box.under:SetVertexColor(line[1], line[2], line[3])
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", b, "TOPLEFT", 4, 0)
    box:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 0)
    box:SetFrameLevel(b:GetFrameLevel() + 5)
    box:SetText(SET_NAMES[index])
    b.label:Hide()
    b.key:Hide()
    b.pen:Hide()
    box:Show()
    GameTooltip:Hide()
    if shown then return end
    box:SetFocus()
    box:HighlightText()
    Say("Type a name, then press Enter. Esc leaves it as it was.", GOLD)
end

local function SetName(index) return index and SET_NAMES[index] or "Off" end
-- NextSet became Ease.StepSet, which also freed a local (the file is at its limit of 200).

-- first: the one a click starts with.
function Ease.StepSet(index, back, first)
    local count, first = #SET_NAMES, (first or 1) - 1
    local at = index and (index - 1 - first) % count + 1
    at = back and (at or count + 1) - 1 or not back and (at or 0) + 1
    index = at >= 1 and at <= count and (at - 1 + first) % count + 1
    if SET_NAMES[index] and not char.sets[index] then
        Say(SET_NAMES[index] .. " has nothing saved. Right-click it to save two.", GOLD)
    end
    return index or nil
end
-- Keeps a row of the settings where it was on the screen. x and y are in screen units.
function Ease.Pin(row, x, y)
    if layoutPending then return end
    local nx, ny = row:GetCenter()
    local dx, dy = options:GetLeft() - nx, options:GetTop() - ny
    options:ClearAllPoints()
    options:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / db.scale + dx, (y - UIParent:GetTop()) / db.scale + dy)
    Ease.pinned = true
end

-- A slider with - and + beside it, five percent a step. live: the change shows
-- while you drag. Otherwise it waits until you let go.
function Ease.Slide(row, get, set, low, high, live)
    local slide = CreateFrame("Button", nil, row)
    row.slide = slide
    slide:SetSize(64, 22)
    slide:SetPoint("RIGHT", -73, 0)
    slide.track = Art(slide, "ARTWORK", "white")
    slide.track:SetPoint("LEFT")
    slide.track:SetSize(64, 3)
    slide.fill = Art(slide, "ARTWORK", "white", 1)
    slide.fill:SetPoint("LEFT")
    slide.knob = Art(slide, "OVERLAY")
    local function Snap(v) return math.min(high, math.max(low, math.floor(v * 20 + .5) / 20)) end
    function slide.Draw()
        local v = slide.at or get()
        local k = math.min(1, math.max(0, (v - low) / (high - low)))
        slide.fill:SetSize(math.max(.5, 64 * k), 3)
        slide.knob:SetPoint("CENTER", slide, "LEFT", 6 + 52 * k, 0)
        row.value:SetText(row.getValue(slide.at))
    end
    local function Under()
        return Snap(low + (high - low) * (GetCursorPosition() / slide:GetEffectiveScale() - slide:GetLeft() - 6) / 52)
    end
    local function Drag()
        local v = Under()
        if v == slide.at then return end
        slide.at = v
        if live then set(v, slide) end
        slide.Draw()
    end
    local function Stop()
        local v = slide.at
        slide.at = nil
        slide:SetScript("OnUpdate", nil)
        return v
    end
    slide:SetScript("OnMouseDown", function()
        GameTooltip:Hide()
        Drag()
        slide:SetScript("OnUpdate", Drag)
    end)
    slide:SetScript("OnMouseUp", function()
        local v = Stop()
        if not v then return end
        if math.abs(v - get()) > .001 then set(v, slide) end
        Click(true)
        RefreshOptions()
        Refresh()
    end)
    slide:SetScript("OnHide", Stop)
    local function Step(by, from)
        local v = Snap(get() + by)
        if math.abs(v - get()) > .001 then set(v, from) end
        Click(by > 0)
        RefreshOptions()
        Refresh()
    end
    for i, by in ipairs({ -.05, .05 }) do
        local b = SmallButton(row, nil, 18, 18, "light")
        b:SetPoint("RIGHT", i == 1 and -141 or -51, 0)
        b.bars = { Art(b, "OVERLAY", "white"), Art(b, "OVERLAY", "white") }
        for n, t in ipairs(b.bars) do
            t:SetPoint("CENTER")
            t:SetSize(n == 1 and 8 or 2, n == 1 and 2 or 8)
            t:SetShown(n <= i)
        end
        b:SetScript("OnClick", function(self) Step(by, self); row:GetScript("OnEnter")(row) end)
        b:SetScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        slide[i == 1 and "less" or "more"] = b
    end
    slide:SetScript("OnEnter", function() if not slide.at then row:GetScript("OnEnter")(row) end end)
    slide:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, way) if slide:IsShown() then Step(way * .05, slide) end end)
    row:SetScript("OnClick", nil)
    row.arrow:Hide()
    row.value:ClearAllPoints()
    row.value:SetPoint("RIGHT", -8, 0)
    Skin(function()
        local look = T.switch
        slide.track:SetVertexColor(unpack(look.off))
        slide.fill:SetVertexColor(unpack(look.on))
        slide.knob:SetTexture(ART .. look.knob)
        slide.knob:SetSize(look.kw * .8, look.kh * .8)
        slide.knob:SetVertexColor(unpack(look.knobOn))
        for _, b in ipairs({ slide.less, slide.more }) do
            for _, t in ipairs(b.bars) do t:SetVertexColor(unpack(IVORY)) end
        end
    end)
end

-- Words that run from one colour into another, letter by letter. at: where the
-- glint is on its way across.
function Ease.Flare(f, words, from, to, at)
    local out, n = {}, #words
    for i = 1, n do
        local k = EaseBoth((i - 1) / math.max(1, n - 1))
        local glint = at and math.max(0, 1 - math.abs(i - at) / 2.5) or 0
        local c = {}
        for j = 1, 3 do
            local v = from[j] + (to[j] - from[j]) * k
            c[j] = math.floor(math.min(1, v + (1 - v) * glint) * 255 + .5)
        end
        out[i] = string.format("|cff%02x%02x%02x%s|r", c[1], c[2], c[3], words:sub(i, i))
    end
    f.plain = words
    f:SetTextColor(1, 1, 1)
    f:SetText(table.concat(out))
end
function Ease.Accent()
    return T.fine and T.slot.wait or T == STYLES.rogue and GREEN or T == STYLES.strike and T.colors.teal or T.colors.gold
end
function Ease.Title(at)
    local fight = InFight()
    local to = fight and IVORY or Ease.Accent()
    Ease.Flare(main.title, fight and "In combat" or sim and "Demo" or "Trinket Helper", fight and T.colors.fight or T.calm, to, at)
    local c = fight and T.colors.fight or to
    main.title.line:SetVertexColor(c[1], c[2], c[3])
    main.title.glow:SetVertexColor(c[1], c[2], c[3])
end
-- Every eight seconds a glint runs over the name.
function Ease.Glint()
    local t = clock % 8
    if t < 1.1 then
        Ease.glinting = true
        Ease.Title(-3 + t / 1.1 * (#main.title.plain + 6))
        main.title.line:SetAlpha(.75 + .25 * math.sin(t / 1.1 * math.pi))
    elseif Ease.glinting then
        Ease.glinting = nil
        Ease.Title()
        main.title.line:SetAlpha(.75)
    end
end

function Make.Options()
    options = CreateFrame("Frame", "TrinketDeckOptions", UIParent)
    options:SetSize(302, 250)
    options:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    options:SetFrameStrata("DIALOG")
    options:SetClampedToScreen(true)
    options:EnableMouse(true)
    Panel(options)
    options:Hide()
    AddOpening(options)
    local title = Text(options, 14, "bold")
    title:SetPoint("LEFT", options, "TOPLEFT", 26, -25)
    options.title = title
    options.rows = {}
    -- The looks, three to a row, on two pages: the originals and one for each class, then the living ones.
    options.styles = {}
    options.page = 1
    local flip = CreateFrame("Button", "TrinketDeckThemes", options)
    options.flip = flip
    flip:SetSize(258, 20)
    flip:SetPoint("TOPLEFT", 22, -42)
    flip:RegisterForClicks("AnyUp")
    flip.label = Text(flip, 11, "bold")
    flip.label:SetPoint("CENTER")
    for i, x in ipairs({ -1, 1 }) do
        local arrow = Art(flip, "ARTWORK", "chevron")
        arrow:SetSize(13, 13)
        arrow:SetPoint(i == 1 and "LEFT" or "RIGHT", -6 * x, 0)
        arrow:SetRotation(i == 1 and math.pi or 0)
        Skin(function() arrow:SetVertexColor(unpack(Ease.Accent())) end)
    end
    function options.Page(n)
        local all = math.ceil(#STYLE_ORDER / 12)
        options.page = (n - 1) % all + 1
        flip:SetShown(all > 1)
        flip.label:SetText(options.page == 1 and "Originals and classes" or all > 2 and "Living themes, " .. options.page - 1 .. " of " .. all - 1 or "Living themes")
        flip.label:SetTextColor(unpack(T.calm))
        for i, b in ipairs(options.styles) do b:SetShown(math.ceil(i / 12) == options.page) end
    end
    flip:SetScript("OnClick", function(self, button)
        Click(true)
        options.Page(options.page + (button == "RightButton" and -1 or 1))
        self:GetScript("OnEnter")(self)
    end)
    flip:SetScript("OnEnter", function(self)
        Ease.Tip(self)
        GameTooltip:SetText("Themes")
        GameTooltip:AddLine("Living themes move all the time, and the whole panel joins in when you swap or use a trinket.", .58, .93, .68, true)
        GameTooltip:AddLine("Click: next page.  Right-click: back", .58, .93, .68, true)
        GameTooltip:Show()
    end)
    flip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    for i, key in ipairs(STYLE_ORDER) do
        local b = SmallButton(options, "TrinketDeckStyle" .. i, 85, 24, nil, #STYLES[key].name > 9 and 9.5 or 11) -- the longest names run a little smaller
        b:SetPoint("TOPLEFT", 22 + (i - 1) % 3 * 87.5, -65 - math.floor((i - 1) % 12 / 3) * 27)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(STYLES[key].name)
        b.style = key
        b:SetScript("OnClick", function() Click(true); ApplyStyle(key) end)
        b:SetScript("OnEnter", function(self)
            Ease.Tip(self)
            GameTooltip:SetText("Theme: " .. STYLES[key].name)
            if STYLES[key].class then GameTooltip:AddLine("Made for the " .. key:gsub("razor", "rogue") .. ". Any character can wear it.", 1, 1, 1, true) end
            if STYLES[key].live then if Ease.more.about[key] then GameTooltip:AddLine(Ease.more.about[key], 1, 1, 1, true) end end
            GameTooltip:AddLine("Changes the look and the animations. Everything works the same. Each of your characters keeps its own.", .58, .93, .68, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        options.styles[i] = b
    end
    local y = -69 - math.ceil(math.min(12, #STYLE_ORDER) / 3) * 27
    -- With isOn, the row shows a switch. Without it, its value and an arrow.
    local function Row(name, value, help, onClick, isOn)
        local b = SettingRow(options, 258, 24)
        b:SetPoint("TOPLEFT", 22, y)
        y = y - 27
        b.name:SetText(name)
        b.title = name
        b.getLabel = function() return name .. ": " .. value() end
        if isOn then
            b.isOn = isOn
            b.switch = Switch(b)
            b.switch:SetPoint("RIGHT", -9, 0)
        else
            b.value = Text(b, 11, "bold")
            b.value:SetPoint("RIGHT", -22, 0)
            b.getValue = value
            b.arrow = Art(b, "ARTWORK", "chevron")
            b.arrow:SetSize(13, 13)
            b.arrow:SetPoint("RIGHT", -7, 0)
            b.arrow:SetAlpha(.6)
        end
        -- right-click goes back a step, and the help keeps up with the value.
        local function Explain(self)
            Ease.Tip(self)
            GameTooltip:SetText(b.getLabel())
            GameTooltip:AddLine(help, .58, .93, .68, true)
            if b.slide then GameTooltip:AddLine("Drag the slider, or click - and +", .58, .93, .68, true)
            elseif not isOn then GameTooltip:AddLine("Click: next.  Right-click: back", .58, .93, .68, true) end
            GameTooltip:Show()
        end
        b:SetScript("OnClick", function(self, button)
            onClick(button == "RightButton")
            Click(true); RefreshOptions(); Refresh(); Explain(self)
        end)
        b:SetScript("OnEnter", Explain)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(options.rows, b)
    end
    Row("When I stealth, wear", function() return SetName(char.stealthSet) end,
        "Puts this profile on every time you go into stealth. After a Vanish it goes on once combat drops. A trinket you picked yourself always wins. Ranked swap pauses until you leave stealth.",
        function(back) char.stealthSet = Ease.StepSet(char.stealthSet, back) end)
    Row("When I mount, wear", function() return SetName(char.mountSet) end,
        "Puts this profile on when you mount up. What you wore before goes back on when you get off. Ranked swap pauses while you ride. A trinket you picked yourself always wins.",
        function(back) char.mountSet = Ease.StepSet(char.mountSet, back, sim and 6 or 4) end)
    Row("After combat, wear", function() return SetName(char.afterSet) end,
        "Puts this profile on when a fight ends, so you're ready for the next one. Not used while Ranked is on.",
        function(back) char.afterSet = Ease.StepSet(char.afterSet, back) end)
    Row("Keep spares in", function()
        return (not char.bag and "Any bag" or char.bag == 0 and "Backpack" or "Bag " .. char.bag)
    end, "Moves your spare trinkets into one bag, and returns them there after each swap. Bag 1 is the one next to your backpack.",
        function(back)
            repeat
                local at = (char.bag or -1) + (back and -1 or 1)
                if at < -1 then at = 4 end
                char.bag = at >= 0 and at <= 4 and at or nil
                local slots = char.bag and C_Container.GetContainerNumSlots(char.bag) or 1
                local _, family = C_Container.GetContainerNumFreeSlots(char.bag or 0)
                local usable = not char.bag or (slots > 0 and (family or 0) == 0)
            until usable
            -- Wait a moment so clicking past a bag doesn't start moving things into it.
            local chosen = char.bag
            gathering = false
            if chosen then
                C_Timer.After(2, function()
                    if sim then sim.gather = sim.char.bag == chosen -- the demo is on: afterwards
                    elseif char.bag == chosen then gathering, gatherSteps = true, 0; StartWorker() end
                end)
            end
        end)
    Row("Size", function(at) return math.floor((at or db.scale) * 100 + .5) .. "%" end,
        "Makes the whole panel bigger or smaller, from 80% to 150%.")
    Ease.Slide(options.rows[#options.rows], function() return db.scale end, function(v, from)
        -- what you clicked stays under the mouse while everything resizes.
        local x, y = from:GetCenter()
        local was = db.scale
        db.scale = v
        ApplyLayout()
        if layoutPending then return Say("The new size goes on when combat ends.", GOLD) end
        Ease.Pin(from, x * was, y * was)
    end, .8, 1.5)
    Row("Background", function(at) return T == STYLES.float and "None" or math.floor((at or db.ground) * 100 + .5) .. "%" end,
        "How solid the panel's background is, from 100% down to 0%. Settings and the ranked list stop at 60%, so you can still read them. The Balance theme has no background to fade.")
    Ease.Slide(options.rows[#options.rows], function() return db.ground end, function(v)
        db.ground = v
        Ease.Fade()
    end, 0, 1, true)
    local fade = options.rows[#options.rows].slide
    Skin(function() -- Balance has no panel to fade
        for _, f in ipairs({ fade, fade.less, fade.more }) do f:SetShown(T ~= STYLES.float) end
    end)
    Row("Trinket tips", function() return db.tips and "On" or "Off" end,
        "Tells you when what you're fighting is immune to your trinket, or when another one should do a lot more damage there. It only asks. Nothing changes unless you say so.",
        function() db.tips = not db.tips; if not db.tips then HZ.HideTip() end end, function() return db.tips end)
    Row("Lock panel in place", function() return db.locked and "On" or "Off" end,
        "Stops the panel being dragged by accident. To move it, turn this off and drag any spot that isn't a trinket.",
        function() db.locked = not db.locked end, function() return db.locked end)
    Row("Sounds", function() return db.sound and "On" or "Off" end,
        "Small click sounds when you press a button here, or line up or cancel a swap.",
        function() db.sound = not db.sound end, function() return db.sound end)
    Row("Animations", function() return db.motion and "On" or "Off" end,
        "Swaps, splashes, slashes and everything else that moves. Turn this off for a still panel.",
        function() db.motion = not db.motion; if not db.motion then StopMotion() end end, function() return db.motion end)
    -- Things to do, rather than things to set, are real buttons.
    y = y - 5
    local function Action(x, label, help, onClick)
        local b = SmallButton(options, nil, 126, 26, "light")
        b:SetPoint("TOPLEFT", x, y)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.getLabel = label
        b.title = label()
        b.action = true
        b:SetScript("OnClick", function() onClick(); Click(true); RefreshOptions(); Refresh(); Ease.Reread(b) end)
        b:SetScript("OnEnter", function(self)
            Ease.Tip(self)
            GameTooltip:SetText(label())
            GameTooltip:AddLine(help, .58, .93, .68, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(options.rows, b)
    end
    Action(22, function() return binding and "Done" or "Set keys" end,
        "Click this, point at any trinket or profile, and press the key you want. Keys on spare trinkets put them in the top slot, and stay with that trinket if it moves. Click again or press Esc when you're done.",
        function()
            if not binding and not InCombatLockdown() then SetPanelShown(true) end -- or there's nothing to point at
            SetBinding(not binding)
        end)
    Action(154, function() return sim and "Stop demo" or "Demo" end,
        "Try swapping, Ranked, profiles and every setting yourself, with a pretend boss. Nothing is really used or swapped, and everything is put back afterwards. The question mark on the panel starts it too.",
        function() SetPanelShown(true); StartPractice() end)
    y = y - 28
    CloseButton(options, function()
        if binding then SetBinding(false) end
        options:Hide()
    end)
    y = y - 2
    Action(22, function() return "What's new" end,
        "What changed in this version and the ones before it.",
        function() Ease.News.ShowNotes() end)
    Action(154, function() return Ease.News.Out() and "Get " .. Ease.News.Out() or "Get updates" end,
        "An add-on can't go online, so it learns about new versions from people in your guild and group who have them. This shows how to update.",
        function() Ease.News.ShowLink() end)
    y = y - 30
    -- Which version this is.
    options.foot = Text(options, 10, "window")
    options.foot:SetPoint("TOP", 0, y - 2)
    y = y - 14
    options:SetHeight(-y + 24)
end

RefreshOptions = function()
    if not options then return end
    Ease.Flare(options.title, "Trinket Helper settings", T.calm, Ease.Accent())
    for _, b in ipairs(options.rows) do
        if b.action then
            b.label:SetText(b.getLabel())
            Tone(b, (binding and b.title == "Set keys" or b.title:find("^Get") and Ease.News.Out()) and "on" or "light")
        elseif b.switch then
            b.switch.Set(b.isOn())
        else
            local value = b.getValue()
            b.value:SetText(value)
            b.value:SetTextColor(unpack(value == "Off" and GREY or GOLD))
            if b.slide then b.slide.Draw() end
        end
    end
    for _, b in ipairs(options.styles) do Tone(b, b.style == db.style and "on" or "normal") end
    options.Page(options.page)
    local out = Ease.News.Out()
    options.foot:SetText(out and "You have " .. Ease.News.Mine() .. ". Version " .. out .. " is out." or "Version " .. Ease.News.Mine())
    options.foot:SetTextColor(unpack(out and Ease.Accent() or GREY))
    main.gear.dot:SetShown(out ~= nil)
    main.gear.dot:SetVertexColor(unpack(Ease.Accent()))
end

-- Opens a window on whichever side of the panel has room.
local function PlaceBeside(window)
    local right = (main:GetRight() or 0) * db.scale
    window:ClearAllPoints()
    if right + (window:GetWidth() + 6) * db.scale > UIParent:GetWidth() then
        window:SetPoint("TOPRIGHT", main, "TOPLEFT", -6, 0)
    else
        window:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    end
end

function Ease.Unpin()
    Ease.pinned = nil
    if options:IsShown() then PlaceBeside(options) end
end

---------------------------------------------------------------- ranked window

local SLOT_LABEL = { both = "Both slots", [TOP] = "Top slot only", [BOTTOM] = "Bottom slot only" }

local function TimeText(seconds)
    if seconds >= 60 then return string.format("%d:%02d", seconds / 60, seconds % 60) end
    return math.ceil(seconds) .. "s"
end

local function RowHelp(b, title, text)
    b:SetScript("OnEnter", function(self)
        Ease.Tip(self)
        GameTooltip:SetText(type(title) == "function" and title() or title)
        GameTooltip:AddLine(type(text) == "function" and text() or text, .58, .93, .68, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
-- After a click the help says what is true now, or goes if its button did.
function Ease.Reread(b)
    if b:IsVisible() then b:GetScript("OnEnter")(b) else GameTooltip:Hide() end
end

---------------------------------------------------------------- auto ranking

function Make.Auto() -- a function, because the file is out of names
local D = TrinketHelperDamage
local known, asked, worth = {}, {}, {} -- what each trinket does; what was already suggested here; what it's worth here
local here, place, since, lastPlace, role = nil, nil, 0, nil, nil
local LEAST = 1.2 -- a suggestion has to be worth at least a fifth more

-- What a trinket does. The text can load late, so nothing is remembered until it's there.
local function Effects(id)
    if known[id] then return known[id] end
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(id)
    if not data or not data.lines or #data.lines < 2 then return nil end
    local lines = {}
    for _, line in ipairs(data.lines) do if line.leftText ~= nil then table.insert(lines, line.leftText) end end
    local read = D.Read(lines)
    if read and #lines > 1 then known[id] = read end
    return read
end

-- Where you are: a dungeon or raid by its number, anywhere else by the zone's name.
local function Where()
    local name, kind, _, _, _, _, _, map = GetInstanceInfo()
    if kind == "party" or kind == "raid" then return map, name end
    return nil, GetRealZoneText and GetRealZoneText() or name or "this zone"
end

local PLURAL = { Undead = "undead", Aquatic = "sea creatures", Mechanical = "machines", Elf = "elves", Dwarf = "dwarves", Worgen = "worgen", Dragonkin = "dragonkin", Naga = "naga" }
local function Them(kind) return PLURAL[kind] or kind:lower() .. "s" end

function HZ.PlaceName()
    if here and not here.sure and here.main then return Them(here.main) end
    return here and here.name or lastPlace or "where you are"
end

local function Count()
    role = D.Role()
    local map, name = Where()
    local level, foe = UnitLevel and UnitLevel("player") or 60, char.auto and char.auto.foe
    here = foe and D.Only(foe, role, level) or D.Here(map, role, level)
    here.name = here.name or name
    wipe(worth)
    local all, seen = {}, {}
    local function Take(id)
        if not id or seen[id] then return end
        seen[id] = true
        local sum, why = D.Worth(Effects(id), here)
        worth[id] = { sum = sum, why = why }
        table.insert(all, id)
    end
    for _, slot in ipairs({ TOP, BOTTOM }) do Take(Worn(slot)) end
    for _, id in ipairs(order) do Take(id) end
    return all
end

-- The best first. What you've ranked yourself breaks ties and follows after, and trinkets that do no damage stay out.
local function Sort()
    local all = Count()
    local mine, list = {}, {}
    for i, id in ipairs(char.rank) do mine[id] = i end
    for i, id in ipairs(all) do if worth[id].sum >= 1 then table.insert(list, id) end worth[id].at = mine[id] or 100 + i end
    table.sort(list, function(a, b)
        local x, y = math.floor(worth[a].sum + .5), math.floor(worth[b].sum + .5)
        if x ~= y then return x > y end
        return worth[a].at < worth[b].at
    end)
    for _, id in ipairs(char.rank) do if not worth[id] or worth[id].sum < 1 then table.insert(list, id) end end
    while #list > MAX_RANKS do table.remove(list) end
    -- A new order has to be clearly better, or it would change after every kill.
    local old = HZ.best
    if old and HZ.bestFor == place and #old == #list then
        local same, was, now = true, 0, 0
        for i = 1, #list do if not worth[old[i]] and not mine[old[i]] then same = false end end
        for i = 1, math.min(2, #list) do was, now = was + (worth[old[i]] and worth[old[i]].sum or 0), now + (worth[list[i]] and worth[list[i]].sum or 0) end
        if same and now < was * 1.05 then return end
    end
    HZ.best, HZ.bestFor = list, place
end

local function Much(sum) return sum < 10 and math.floor(sum + .5) or math.floor(sum / 10 + .5) * 10 end
-- Short for the row, or a full sentence. The second value: true for a match, false for an immunity.
function HZ.Reason(id, long)
    local w = worth[id]
    if not w or w.sum < 1 and not (w.why and w.why.immune) then
        return long and "It does no damage we can read, so it comes after the ones that do." or "No damage"
    end
    local why = w.why
    local about = "About " .. Much(w.sum) .. " damage a minute here, by our estimate."
    if why and why.immune then
        return long and about .. " " .. (here.picked and "Some you fought were" or why.share >= 50 and "Most" or "Some") .. (here.picked and "" or " enemies here are") .. " immune to " .. why.immune:lower() .. "." or "Immune here", false
    elseif why then
        return long and about .. (why.only and " It works on " .. Them(why.kind) .. (here.picked and "." or ", and they're here.") or " It hits " .. Them(why.kind) .. " " .. why.times .. " times as hard.")
            or (why.only and "" or "x" .. why.times .. " ") .. why.kind, true
    end
    return long and about or "~" .. Much(w.sum)
end

-- foe: one kind of enemy to rank for. Without it, wherever you are.
function HZ.Auto(on, foe)
    if sim then return Say("Auto ranking works on your real trinkets, after the demo.", GOLD) end
    if on then
        Scan()
        local before = char.auto
        HZ.best = nil
        char.auto = { was = char.ranked == true, place = place, foe = foe }
        if before then char.auto.was = before.was end
        Sort()
        if #HZ.best == 0 then char.auto = before; return Say("None of your trinkets do damage we can read.", GOLD) end
        HZ.HideTip()
        SetRanked(true)
        Say("Auto ranking is on for " .. HZ.PlaceName() .. ".", TEAL)
    elseif char.auto then
        local was = char.auto.was
        char.auto = nil
        HZ.HideTip()
        SetRanked(was)
        Say(was and "Your own order is back." or "Auto ranking is off, and so is Ranked.", TEAL)
    end
    Refresh()
end

-- Is a worn trinket wasted here, and is there a better one in your bags?
local function Suggest()
    local all = Count()
    if not here.sure and here.count < 2 then return end -- one enemy says too little
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = Worn(slot)
        local w = id and worth[id]
        if w and not Locked(slot) and not queue[slot] then
            local wasted = w.why and w.why.immune and w.why.share >= 40 and w.why.loss >= .4
            local best
            for _, other in ipairs(all) do
                if other ~= Worn(TOP) and other ~= Worn(BOTTOM) and not LockedSlot(other) and not HZ.Resting(other) and (not best or worth[other].sum > worth[best].sum) then best = other end
            end
            local b = best and worth[best]
            local match = b and w.sum >= 1 and b.why and b.why.kind and b.sum >= w.sum * 1.3
            if b and b.sum >= 10 and b.sum >= w.sum * LEAST and (wasted or match) then
                local key = tostring(place) .. id .. ">" .. best
                if not asked[key] then return { key = key, slot = slot, old = id, new = best, wasted = wasted and w.why.immune, why = b.why, gain = b.sum - w.sum } end
            end
        end
    end
end

-- Twice a second: notice a new place, keep the order fresh, and speak up when it helps.
local wait = 0
function HZ.Watch()
    if sim or not main then return end
    if HZ.Dead and HZ.Dead() then return end -- running back in isn't leaving
    local map, name = Where()
    local now = map or name
    if now ~= place then
        place, since, wait = now, GetTime(), GetTime() + 3
        D.Forget()
        wipe(asked)
        if HZ.tip:IsShown() then HZ.HideTip() end
        if char.auto and HZ.best == nil then Sort() end -- just logged in
    end
    if D.changed or HZ.bagged ~= #order then
        D.changed, HZ.bagged, HZ.stale = nil, #order, true
    end
    if char.auto and not char.ranked then char.auto = nil end
    if InFight() then wait = math.max(wait, GetTime() + 1.5) return end
    if GetTime() < wait then return end
    if char.auto then
        if char.auto.place ~= place then
            if map and TrinketHelperPlaces.list[map] and not char.auto.foe then
                char.auto.place = place -- on to the next dungeon, and its order
                HZ.stale = true
                lastPlace = nil
            elseif not HZ.tip:IsShown() then
                char.auto.place = place -- asked once, however the card closes
                HZ.ShowTip({ back = true })
            end
        end
        if HZ.stale or HZ.bestFor ~= place then HZ.stale = false; Sort(); rankRetryAt = 0; Refresh() end
    elseif db.tips and HZ.stale ~= false and not HZ.tip:IsShown() and not HasQueue() and not HZ.Riding() and not (char.stealthSet and IsStealthed()) then
        HZ.stale = false
        local found = Suggest()
        if found then asked[found.key] = true; HZ.ShowTip(found) end
    end
end

-- Pick who you're farming, instead of letting it look around.
function Make.Foes()
    local f = CreateFrame("Frame", "TrinketHelperFoes", UIParent)
    HZ.foes = f
    f:SetSize(418, 272)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    Panel(f)
    f:Hide()
    AddOpening(f)
    f.title = Text(f, 13, "bold")
    f.title:SetPoint("LEFT", f, "TOPLEFT", 26, -25)
    f.title:SetText("What are you fighting?")
    f.list = {}
    local function Add(kind, x, y, width)
        local b = SmallButton(f, nil, width, 23, "light")
        b:SetPoint("TOPLEFT", x, y)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(kind or "Whoever is where I am")
        b.kind = kind
        b:SetScript("OnClick", function()
            GameTooltip:Hide()
            Click(true)
            HZ.Auto(true, kind)
            f.Back()
        end)
        RowHelp(b, kind and "Rank for " .. Them(kind) or "Rank for where I am", kind and function()
            return "Puts the trinkets that should do the most to " .. Them(kind) .. " first, wherever you are." .. (b.made and " You have one made for them." or "")
        end or "Goes by the dungeon you're in. Outdoors, by what you've been fighting.")
        table.insert(f.list, b)
    end
    Add(nil, 24, -44, 370)
    for i, kind in ipairs(D.KINDS) do Add(kind, 24 + (i - 1) % 4 * 93, -71 - math.floor((i - 1) / 4) * 26, 91) end
    f.foot = Text(f, 10, "window")
    f.foot:SetPoint("BOTTOMLEFT", 24, 22)
    f.foot:SetText("Lit up: you carry a trinket made for these.")
    Skin(function()
        f.title:SetTextColor(unpack(Ease.Accent()))
        f.foot:SetTextColor(unpack(GREY))
    end)
    -- It takes the list's place while it's open, and gives it back.
    function f.Back() f:Hide(); PlaceBeside(ranks); ranks:Show(); RefreshRanks() end
    function f.Open()
        ranks:Hide()
        f:SetScale(db.scale)
        PlaceBeside(f)
        f:Show()
    end
    CloseButton(f, f.Back)
    f:HookScript("OnShow", function()
        if not sim then Scan() end
        for _, b in ipairs(f.list) do
            b.made = false
            if b.kind then
                for _, id in ipairs({ Worn(TOP) or 0, Worn(BOTTOM) or 0, unpack(order) }) do if id > 0 and D.MadeFor(Effects(id), b.kind) then b.made = true end end
            end
            Tone(b, b.made and "on" or "light")
        end
    end)
    for _, other in ipairs({ ranks, options }) do other:HookScript("OnShow", function() f:Hide() end) end
    main:HookScript("OnHide", function() f:Hide() end)
end

function HZ.HideTip() if HZ.tip then HZ.tip:Hide() end end

-- The card itself. Two pictures and an arrow say most of it.
function Make.Tip()
    local f = CreateFrame("Frame", "TrinketHelperTip", UIParent)
    HZ.tip = f
    f:SetSize(330, 154)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    Panel(f)
    f:Hide()
    AddOpening(f)
    f.title = Text(f, 13, "bold")
    f.title:SetPoint("LEFT", f, "TOPLEFT", 26, -25)
    f.title:SetWidth(250)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.icons = {}
    for i = 1, 2 do
        local b = CreateFrame("Button", nil, f)
        DressIcon(b, "spot")
        Skin(function() Resize(b, T == STYLES.strike and 40 or 34, 34) end)
        b:SetPoint("CENTER", f, "TOPLEFT", i == 1 and 42 or 102, -66)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick", function(self, button) if button == "RightButton" then Describe(self, self.id) end end)
        b:HookScript("OnEnter", function(self)
            Ease.Tip(self)
            GameTooltip:SetText(ItemName(self.id))
            GameTooltip:AddLine((HZ.Reason(self.id, true)), 1, 1, 1, true)
            Hint(GameTooltip, "Right-click: description")
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function(self) self.described = false; GameTooltip:Hide() end)
        f.icons[i] = b
    end
    f.arrow = Art(f, "ARTWORK", "chevron")
    f.arrow:SetSize(14, 14)
    f.arrow:SetPoint("CENTER", f, "TOPLEFT", 72, -66)
    f.name = Text(f, 11, "bold")
    f.name:SetPoint("TOPLEFT", 130, -42)
    f.name:SetWidth(178)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.words = Text(f, 11, "window")
    f.words:SetJustifyH("LEFT")
    f.words:SetWordWrap(true)
    f.words:SetMaxLines(3)
    f.words:SetJustifyV("TOP")
    f.words.lines = 3
    f.buttons = {}
    for i, width in ipairs({ 110, 80, 80 }) do
        local b = SmallButton(f, "TrinketHelperTip" .. i, width, 24, i == 1 and "on" or "light", 11)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b:SetPoint("BOTTOMLEFT", 22 + (i == 1 and 0 or i == 2 and 116 or 202), 18)
        b:SetScript("OnClick", function() GameTooltip:Hide(); f.does[i]() end)
        RowHelp(b, function() return b.label:GetText() or "" end, function() return f.help[i] end)
        f.buttons[i] = b
    end
    Skin(function()
        f.title:SetTextColor(unpack(Ease.Accent()))
        f.words:SetTextColor(unpack(IVORY))
        f.name:SetTextColor(unpack(IVORY))
        f.arrow:SetVertexColor(unpack(Ease.Accent()))
    end)
    CloseButton(f, function() f.does[3]() end)
    f:SetScale(db.scale)
end

function HZ.ShowTip(s)
    local f = HZ.tip
    f.about = s
    local labels
    if s.back then
        f.title:SetText("Keep Auto ranking on?")
        f.words:SetText((char.auto.foe and "You've moved on. It's still set to " .. Them(char.auto.foe) .. "." or "You've left the place it was made for.") .. " Your own order is saved, and one click brings it back.")
        labels = { "My own order", "Keep it on", "" }
        f.help = { "Turns Auto ranking off. Ranked goes back to how you had it.", "Auto ranking goes on choosing, from what you fight here.", "" }
        f.does = { function() Click(true); HZ.Auto(false) end, function() Click(true); char.auto.place = place; f:Hide() end, function() Click(false); char.auto.place = place; f:Hide() end }
    else
        local much = s.gain and Much(s.gain)
        f.title:SetText((HZ.PlaceName():gsub("^%l", string.upper)))
        f.name:SetText("Try " .. ItemName(s.new))
        f.words:SetText((s.wasted and (worth[s.old].why.share >= 50 and "Most" or "Many") .. " are immune to " .. s.wasted:lower() .. "."
            or s.why.only and "Made for " .. Them(s.why.kind) .. "." or "Hits " .. Them(s.why.kind) .. " " .. s.why.times .. " times as hard.")
            .. " About " .. much .. " more damage a minute.")
        labels = { "Auto ranking", "Just swap", "Not now" }
        f.help = { "Keeps your most damaging trinkets on for " .. HZ.PlaceName() .. ". Your own order is saved, and we'll ask about going back when you leave.",
            "Puts " .. ItemName(s.new) .. " on in place of " .. ItemName(s.old) .. ", and changes nothing else.", "Keeps what you're wearing. This one won't be suggested here again." }
        f.does = { function() Click(true); HZ.Auto(true) end, function() f:Hide(); Pick(s.new, s.slot) end, function() Click(false); f:Hide() end }
        for i, id in ipairs({ s.old, s.new }) do
            f.icons[i].id = id
            f.icons[i].icon:SetTexture(ItemIcon(id))
            f.icons[i].icon:SetDesaturated(i == 1)
            f.icons[i].icon:SetAlpha(i == 1 and .6 or 1)
        end
    end
    for _, x in ipairs({ f.icons[1], f.icons[2], f.arrow, f.name }) do x:SetShown(not s.back) end
    f.words:ClearAllPoints()
    f.words:SetPoint("TOPLEFT", s.back and 24 or 130, s.back and -48 or -59)
    f.words:SetSize(s.back and 282 or 178, s.back and 28 or 42)
    f:SetHeight(s.back and 128 or 154)
    for i, b in ipairs(f.buttons) do b.label:SetText(labels[i]); b:SetShown(labels[i] ~= "") end
    -- Under the panel, or above it when there's no room.
    f:ClearAllPoints()
    local foot = bench:IsShown() and bench or Ease.mini
    local low = ((foot:GetBottom() or 300) - 160) * db.scale
    if not main:IsVisible() then f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    elseif low < 0 then f:SetPoint("BOTTOM", main, "TOP", 0, 6)
    else f:SetPoint("TOP", foot, "BOTTOM", 0, -8) end
    f:Show()
    Click(true)
    if s.back or not Moving() then return end
    -- The old one steps aside, the arrow points, and the new one arrives with the theme's own "ready" move.
    local a, b = f.icons[1], f.icons[2]
    Tween(f.arrow, "come", .3, function(k) f.arrow:SetAlpha(k); f.arrow:SetPoint("CENTER", f, "TOPLEFT", 66 + 6 * EaseOut(k), -66) end, nil, .15)
    Tween(b, "tip", .35, function(k) b:SetAlpha(k); b:SetPoint("CENTER", f, "TOPLEFT", 92 + 10 * EaseOut(k), -66) end, function() T.moves.ready(b, b.h) end, .3)
end
end
Make.Auto()

function Make.RankRow(i)
    local row = SmallButton(ranks, nil, 418, 24)
    row:SetPoint("TOPLEFT", 22, -72 - (i - 1) * 26)
    row.index = i
    row.number = Text(row, 12, "bold")
    row.number:SetPoint("CENTER", row, "LEFT", 13, 0)
    row.number:SetText(i)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 24, 0)
    row.icon:SetTexCoord(.07, .93, .07, .93)
    row.icon:AddMaskTexture(Mask(row, row.icon, "spot"))
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", 50, 0)
    row.label:SetWidth(130)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.label.names = true
    row.state = Text(row, 11, "window")
    row.state:SetPoint("RIGHT", -184, 0)
    local function Small(text, width, right, onClick)
        local b = SmallButton(row, nil, width, 18, "light")
        b:SetPoint("RIGHT", right, 0)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(text)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick", function(_, button) onClick(button); RanksChanged(); Ease.Reread(b) end)
        return b
    end
    row.up = Small("Up", 26, -56, function() Pixel.moved = char.rank[i]; MoveRank(i, i - 1) end)
    row.down = Small("Dn", 26, -28, function() Pixel.moved = char.rank[i]; MoveRank(i, i + 1) end)
    row.remove = Small("X", 22, -4, function() table.remove(char.rank, i) end)
    row.lock = Small("Lock", 40, -86, function()
        local id = HZ.List()[i]
        local slot = LockedSlot(id)
        SetLock(id, not slot and TOP or slot == TOP and BOTTOM or nil)
    end)
    row.keep = Small("", 44, -130, function(button)
        local id = HZ.List()[i]
        if IsShiftKeyDown() then
            char.keep[id] = nil
        else
            char.keep[id] = math.min(math.max(120, EffectTime(id)), math.max(0, KeepTime(id) + (button == "RightButton" and -5 or 5)))
        end
    end)
    RowHelp(row.lock, function()
        local slot = LockedSlot(HZ.List()[i])
        return slot and "Locked in the " .. SLOT_NAME[slot] .. " slot" or "Not locked"
    end, "Click to change: top slot, bottom slot, or not locked. A locked trinket goes in that slot and is never swapped out, even on cooldown.")
    RowHelp(row.keep, function()
        local id = HZ.List()[i]
        return "Keep on after use: " .. KeepTime(id) .. " sec" .. (char.keep[id] and " (set by you)" or " (from its description)")
    end, "After you use this trinket, it stays on this long so its effect isn't cut short. Left-click adds 5 seconds, right-click takes 5 off, Shift-click goes back to the time in its description.")
    RowHelp(row.up, "Move up", "Higher trinkets are worn first.")
    RowHelp(row.down, "Move down", "Higher trinkets are worn first.")
    RowHelp(row.remove, "Take off the list", "Ranked swap will ignore this trinket.")
    RowHelp(row, function() return "Rank " .. i .. ": " .. ItemName(HZ.List()[i]) end,
        function() return char.auto and HZ.Reason(HZ.List()[i], true) .. " Right-click: description" or "Drag it onto another row to move it, or use Up and Dn. Right-click: description" end)
    -- With Auto ranking on, why it's here stands where the buttons to move it were.
    row.why = Text(row, 10, "window")
    row.why:SetPoint("RIGHT", -7, 0)
    row.why:SetWidth(76)
    row.why:SetJustifyH("RIGHT")
    row.why:SetWordWrap(false)
    row:HookScript("OnLeave", function(self) self.described = false end)
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then Describe(self, HZ.List()[i]) end
    end)
    row:RegisterForDrag("LeftButton")
    local function RowUnderMouse()
        for _, other in ipairs(ranks.rows) do
            if other ~= row and other:IsShown() and other:IsMouseOver() then
                return other, other.index < i and "above" or "below"
            end
        end
    end
    row:SetScript("OnDragStart", function(self) if char.auto then return Say("Auto ranking keeps this order. Turn it off to change yours.", GOLD) end Pixel.Lift(self, char.rank[i], RowUnderMouse) end)
    row:SetScript("OnDragStop", function(self)
        if char.auto then return end
        Pixel.Drop(RowUnderMouse() ~= nil)
        for _, other in ipairs(ranks.rows) do
            if other ~= self and other:IsShown() and other:IsMouseOver() then
                Pixel.moved = char.rank[i]
                MoveRank(i, other.index)
                return RanksChanged()
            end
        end
    end)
    ranks.rows[i] = row
end

function Make.RankAdd(i)
    local b = CreateFrame("Button", nil, ranks)
    DressIcon(b, "spot")
    Skin(function() Resize(b, T == STYLES.strike and 34 or 28, 28) end)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self, button)
        if not self.id then return end
        if button == "RightButton" then return Describe(self, self.id) end
        AddRank(self.id)
        self.described = false
        GameTooltip:Hide()
        RanksChanged()
    end)
    -- SetScript would throw away the hover growth DressIcon hooked on.
    b:HookScript("OnEnter", function(self)
        Ease.Tip(self)
        GameTooltip:SetText(ItemName(self.id))
        Hint(GameTooltip, "Click: add to the list.  Right-click: description")
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function(self) self.described = false; GameTooltip:Hide() end)
    ranks.adds[i] = b
end

function Make.Ranks()
    ranks = CreateFrame("Frame", "TrinketDeckRanks", UIParent)
    ranks:SetSize(462, 200)
    ranks:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    ranks:SetFrameStrata("DIALOG")
    ranks:SetClampedToScreen(true)
    ranks:EnableMouse(true)
    Panel(ranks)
    ranks:Hide()
    ranks.rows, ranks.adds = {}, {}
    AddOpening(ranks)
    local title = Text(ranks, 14, "bold")
    title:SetPoint("LEFT", ranks, "TOPLEFT", 26, -25)
    title:SetText("Ranked Trinket Swap")
    local sub = Text(ranks, 11, "window")
    sub:SetPoint("TOPLEFT", 23, -42)
    sub:SetText("Your best ready trinkets go on when combat ends.")
    ranks.sub = sub
    for i = 1, MAX_RANKS do Make.RankRow(i) end
    ranks.keepTitle = Text(ranks, 11, "window")
    ranks.keepTitle:SetPoint("BOTTOM", ranks, "TOPLEFT", 288, -71) -- same place, but not tied to a row that moves
    ranks.keepTitle:SetText("Keep on")
    ranks.addTitle = Text(ranks, 11, "window")
    Skin(function()
        for _, words in ipairs({ sub, ranks.keepTitle, ranks.addTitle }) do words:SetTextColor(unpack(GREY)) end
    end)
    for i = 1, MAX_SPOTS do Make.RankAdd(i) end
    -- Ranked swap on the left, and which slots it may change on the right.
    local power = SettingRow(ranks, 142, 30)
    ranks.power = power
    power.name:SetText("Ranked swap")
    power.switch = Switch(power)
    power.switch:SetPoint("RIGHT", -9, 0)
    power:SetScript("OnClick", function() SetRanked(not char.ranked); Click(char.ranked); RefreshRanks(); Ease.Reread(power) end)
    RowHelp(power, function() return "Ranked swap: " .. (char.ranked and "On" or "Off") end,
        "When you use a trinket, the next ready one goes on. The better one comes back when it's ready again. If they're all down, your highest ranked go on. Swaps wait for combat to drop.")
    local own = SettingRow(ranks, 418, 30)
    ranks.auto = own
    own.name:SetText("Auto ranking")
    own.switch = Switch(own)
    own.switch:SetPoint("RIGHT", -9, 0)
    own.where = Text(own, 11, "window")
    own.where:SetPoint("RIGHT", -152, 0)
    own.where:SetWidth(160)
    own.where:SetJustifyH("RIGHT")
    own.where:SetWordWrap(false)
    own.pick = SmallButton(own, nil, 94, 21, "light")
    own.pick:SetPoint("RIGHT", -51, 0)
    own.pick.label:ClearAllPoints()
    own.pick.label:SetPoint("CENTER")
    own.pick.label:SetText("Pick enemy")
    own.pick:SetScript("OnClick", function() Click(true); GameTooltip:Hide(); HZ.foes.Open() end)
    RowHelp(own.pick, "Pick what you're farming", "Ranks for one kind of enemy, such as naga or undead, instead of the place you're in.")
    own:SetScript("OnClick", function() HZ.Auto(char.auto == nil); Click(char.auto ~= nil); RefreshRanks(); Ease.Reread(own) end)
    RowHelp(own, function() return "Auto ranking: " .. (char.auto and "On" or "Off") end,
        "Puts the trinkets that should do the most damage here first. It reads what each one does, knows who lives in each dungeon, and learns who is immune as you fight. Your own order is kept, and comes back when you turn this off.")
    local where = SettingRow(ranks, 270, 30)
    ranks.where = where
    where:EnableMouse(false)
    where.name:SetText("Swaps in")
    ranks.picks = {}
    for i, choice in ipairs({ { "both", "Both" }, { TOP, "Top" }, { BOTTOM, "Bottom" } }) do
        local b = SmallButton(where, nil, 62, 21, "light")
        b:SetPoint("RIGHT", -6 - (3 - i) * 64, 0)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(choice[2])
        b.choice = choice[1]
        b:SetScript("OnClick", function()
            Click(true)
            char.rankSlots = choice[1]
            wipe(hold)
            RankStep()
            Go()
            RefreshRanks()
        end)
        RowHelp(b, "Swaps in: " .. SLOT_LABEL[choice[1]],
            "Choose which slots ranked swap may change. To keep one trinket on for good, use its Lock button above.")
        ranks.picks[i] = b
    end
    CloseButton(ranks, function() ranks:Hide() end)
end

RefreshRanks = function()
    if not ranks or not ranks:IsShown() then return end
    Pixel.Glide()
    local list = HZ.List()
    local shown = math.min(#list, MAX_RANKS)
    for i, row in ipairs(ranks.rows) do
        local id = list[i]
        row:SetShown(id ~= nil)
        if id then
            row.icon:SetTexture(ItemIcon(id))
            for _, b in ipairs({ row.up, row.down, row.remove }) do b:SetShown(not char.auto) end
            row.why:SetShown(char.auto ~= nil)
            if char.auto then
                local words, good = HZ.Reason(id)
                row.why:SetText(words)
                row.why:SetTextColor(unpack(good == nil and GREY or good and GOLD or { 1, .5, .4 }))
            end
            row.label:SetText(ItemName(id))
            row.up:SetAlpha(i > 1 and 1 or .3)
            row.down:SetAlpha(i < #list and 1 or .3)
            local slot = LockedSlot(id)
            row.lock.label:SetText(slot == TOP and "Top" or slot == BOTTOM and "Bot" or "Lock")
            Tone(row.lock, slot and "on" or "light")
            row.keep.label:SetText(KeepTime(id) .. "s")
            row.keep.label:SetTextColor(unpack(char.keep[id] and GOLD or IVORY))
            local _, left = CooldownOf(id)
            local on = Worn(TOP) == id or Worn(BOTTOM) == id
            if not Owned(id) then
                row.state:SetText("away"); row.state:SetTextColor(unpack(GREY))
            elseif left > 0 then
                row.state:SetText(TimeText(left)); row.state:SetTextColor(1, .5, .4)
            else
                row.state:SetText(on and "on" or "ready"); row.state:SetTextColor(unpack(TEAL))
            end
        end
    end
    ranks.keepTitle:SetShown(#list > 0)
    local y = -72 - shown * 26 - 4
    ranks.addTitle:ClearAllPoints()
    ranks.addTitle:SetPoint("TOPLEFT", 23, y)
    ranks.addTitle:SetText(char.auto and "Your own order is saved. It's back when this is off." or #char.rank == 0 and "Click your best trinket first, then the next:" or "Click to add:")
    ranks.sub:SetText(char.auto and "Most damage first for " .. HZ.PlaceName() .. ", estimated." or "Your best ready trinkets go on when combat ends.")
    y = y - 16
    local n = 0
    for _, id in ipairs(order) do
        if not char.auto and not RankOf(id) and n < MAX_SPOTS then
            n = n + 1
            local b = ranks.adds[n]
            b.id = id
            b.icon:SetTexture(ItemIcon(id))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 23 + ((n - 1) % 12) * 33, y - math.floor((n - 1) / 12) * 32)
            b:Show()
        end
    end
    if n == 0 and not char.auto then ranks.addTitle:SetText(#order == 0 and "You have no trinkets with you yet." or "All your trinkets are on the list.") end
    for i = n + 1, MAX_SPOTS do ranks.adds[i].id = nil; ranks.adds[i]:Hide() end
    y = y - math.ceil(n / 12) * 32 - 6
    ranks.power:ClearAllPoints()
    ranks.power:SetPoint("TOPLEFT", 22, y)
    ranks.power.switch.Set(char.ranked)
    ranks.where:ClearAllPoints()
    ranks.where:SetPoint("TOPLEFT", 170, y)
    ranks.where:SetAlpha(char.ranked and 1 or .55)
    for _, b in ipairs(ranks.picks) do Tone(b, b.choice == char.rankSlots and "on" or "light") end
    y = y - 34
    ranks.auto:ClearAllPoints()
    ranks.auto:SetPoint("TOPLEFT", 22, y)
    ranks.auto.switch.Set(char.auto ~= nil)
    ranks.auto.where:SetText(char.auto and HZ.PlaceName():gsub("^%l", string.upper) or "Most damage for where you are")
    ranks.auto.where:SetTextColor(unpack(char.auto and GOLD or GREY))
    ranks:SetHeight(-y + 56)
end

function Ease.OpenRanks()
    if not ranks:IsShown() then Ease.ToggleRanks() else ranks:Hide() end
end

local function ToggleRanks()
    if options:IsShown() then
        if binding then SetBinding(false) end
        options:Hide()
    end
    PlaceBeside(ranks)
    ranks:SetShown(not ranks:IsShown())
    Scan()
    RefreshRanks()
end

Ease.ToggleRanks = ToggleRanks

local function ToggleOptions()
    if options:IsShown() and binding then SetBinding(false) end
    ranks:Hide()
    PlaceBeside(options)
    options:SetShown(not options:IsShown())
    for i, b in ipairs(options.styles) do if b.style == db.style then options.page = math.ceil(i / 12) end end
    RefreshOptions()
end

Ease.ToggleOptions = ToggleOptions

ApplyLayout = function()
    if InCombatLockdown() then layoutPending = true return end
    layoutPending = false
    main:SetScale(db.scale)
    options:SetScale(db.scale)
    ranks:SetScale(db.scale)
    if HZ.tip then HZ.tip:SetScale(db.scale); HZ.foes:SetScale(db.scale) end
    -- Letters come out wider or narrower at a new size, so everything is measured again.
    for _, f in ipairs(Words) do f.seen = nil end
    for _, b in ipairs(setButtons) do b.fitState = nil end
    for _, b in ipairs(spots) do b.keyState = nil end
    main:ClearAllPoints()
    local p = db.pos
    -- Saved in screen units, so changing the size keeps the corner in place.
    main:SetPoint("CENTER", UIParent, "CENTER", p.x / db.scale, p.y / db.scale)
end

SetPanelShown = function(on)
    db.shown = on
    if InCombatLockdown() then
        shownPending = true
        Say("The panel can only hide or show out of combat.", GOLD)
        return
    end
    shownPending = false
    main:SetShown(on)
    if not on then
        EndPractice() -- hidden, it would keep your real trinkets waiting
        if binding then SetBinding(false) end
        options:Hide()
        ranks:Hide()
    end
end

local function StopMoving()
    if not main.moving then return end
    main.moving = false
    main:StopMovingOrSizing()
    local x, y = main:GetCenter()
    local ux, uy = UIParent:GetCenter()
    db.pos = { x = x * db.scale - ux, y = y * db.scale - uy }
    ApplyLayout()
end

function Make.Minimap()
    local b = CreateFrame("Button", "TrinketDeckMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ART .. "icon")
    icon:SetSize(21, 21)
    icon:SetPoint("CENTER", 0, 1)
    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    local function Place()
        local r = Minimap:GetWidth() / 2 + 6
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(db.angle) * r, math.sin(db.angle) * r)
    end
    Place()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            db.angle = math.atan2(cy / s - my, cx / s - mx)
            Place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ToggleOptions() else SetPanelShown(not db.shown) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Trinket Helper")
        Hint(GameTooltip, "Left-click: show or hide the panel")
        Hint(GameTooltip, "Right-click: settings")
        Hint(GameTooltip, "Drag: move this button")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Puts on a style: colours, fonts, art and where everything sits.
ApplyStyle = function(key)
    db.style = STYLES[key] and key or "rogue"
    if char and not sim then char.style = db.style end
    if InCombatLockdown() then
        stylePending = true
        RefreshOptions()
        return Say("The new theme goes on when combat ends.", GOLD)
    end
    stylePending = false
    StopMotion()
    T = STYLES[db.style]
    for into, from in pairs({ [GOLD] = T.colors.gold, [TEAL] = T.colors.teal, [GREY] = T.colors.grey, [IVORY] = T.colors.ivory }) do
        into[1], into[2], into[3] = from[1], from[2], from[3]
    end
    for name, size in pairs({ TrinketDeckCountBig = 24, TrinketDeckCount = 14 }) do
        if _G[name]:SetFont(ART .. T.bold, size, "OUTLINE") == false then _G[name]:SetFont(STANDARD_TEXT_FONT, size - 2, "OUTLINE") end
    end
    for _, apply in ipairs(skins) do apply(T) end
    Ease.Fade()

    main:SetSize(T.main[1], T.main[2])
    main:EnableMouse(false) -- the surface behind it takes the mouse, so folding never touches this one
    case:EnableMouse(T ~= STYLES.float)
    bench:EnableMouse(false)
    for slot, b in pairs(equipped) do
        Resize(b, T.slot.w, T.slot.h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", T.slot.x[slot == TOP and 1 or 2], T.slot.y)
        b.waitingId, b.gripped = nil, nil -- draw it afresh, also when nothing waits any more
        b.icon:SetAlpha(1)
    end
    local look = T.bench
    for i, b in ipairs(spots) do
        local row = math.floor((i - 1) / COLS)
        Resize(b, T.spot.w, T.spot.h)
        if b.waiting then Light(b, T.spot.wait) end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", look.x + ((i - 1) % COLS) * look.px - row * look.lean, look.y - row * look.py)
    end
    main.title:ClearAllPoints()
    if T.title[1] == "LEFT" then
        main.title:SetPoint("LEFT", main, "TOPLEFT", T.title[2], T.title[3] - 9)
    else
        main.title:SetPoint("CENTER", main, "TOP", T.title[2], T.title[3] - 8)
    end
    main.grab:ClearAllPoints()
    main.grab:SetPoint("CENTER", main.title, "CENTER", 0, 0)
    main.grab:SetSize(T == STYLES.float and 80 or 120, 26)
    rankButton:SetSize(T.rank[3], T.rank[4])
    rankButton:ClearAllPoints()
    rankButton:SetPoint("TOPLEFT", T.rank[1], T.rank[2])
    main.gear:SetSize(T.gear[3], T.gear[3])
    main.gear:ClearAllPoints()
    main.gear:SetPoint("CENTER", main, "TOP", 81, T.title[3] - 8)
    status:ClearAllPoints()
    local side = T == STYLES.strike and 8 or 22
    status:SetPoint("TOPLEFT", bench, "BOTTOMLEFT", side, look.tail - look.footY)
    status:SetPoint("TOPRIGHT", bench, "BOTTOMRIGHT", -side, look.tail - look.footY)
    status:SetJustifyH(look.foot)
    status.untilTime = 0
    Refresh()
    RefreshOptions()
    if Moving() then
        for _, frame in ipairs({ bench, case }) do Tween(frame, "style", .25, function(k) frame:SetAlpha(EaseOut(k)) end) end
        for i, b in ipairs({ equipped[TOP], equipped[BOTTOM] }) do
            Tween(b, "restyle", .15, function() end, function() T.moves.ready(b, b.h) end, i * .08)
        end
    end
end

-- The parts that keep moving on their own: floating, dripping, stripes, throbs.
local function Idle(dt)
    local wave = math.sin(clock * 7)
    for slot, b in pairs(equipped) do
        if b.next:IsShown() then
            -- leave its size alone until it has finished arriving.
            if T == STYLES.float then b.next.dy = 2 + 2.5 * wave
            elseif not b.next.arriving and not T.fine then b.next.scale = 1.03 + .05 * wave end
            Pose(b.next)
            if T == STYLES.rogue and not b.gripped then b.lit:SetAlpha(.72 + .28 * wave) end
        end
        DrawWipe(b)
    end
    for _, b in ipairs(spots) do if b.coolStart and b.id then DrawWipe(b) end end
    if T == STYLES.rogue and char.ranked then
        local k = clock % 1.9 / 1.9
        local fall = k < .6 and 0 or (k - .6) / .4
        main.drop:SetPoint("RIGHT", rankButton.label, "LEFT", -2, 1 - 9 * fall * fall)
        main.drop:SetAlpha(1 - fall)
    end
    if main.stripes:IsShown() then
        local shift = -clock * 1.6 % 1
        main.stripes:SetTexCoord(shift, shift + 300 / 34, 0, 1)
    end
    Ease.Glint()
    main.help.halo:SetShown(not db.toured)
    if not db.toured then main.help.halo:SetAlpha(.35 + .3 * math.sin(clock * 2.6)) end
    if main.gear.turning then
        main.gear.angle = (main.gear.angle or 0) - 3 * dt -- same speed at any frame rate
        main.gear.cog:SetRotation(main.gear.angle)
    end
end

function Make.Slabs()
    -- Strike's slanted header, with stripes that run while you fight, and the
    -- slabs its pockets sit on. One slab per row, each stepping left.
    main.bar = Art(case, "BORDER", "e_bar", 2)
    main.bar:SetSize(303, 29)
    main.bar:SetPoint("TOPLEFT", 8, -4)
    main.bar:SetVertexColor(BLACK[1], BLACK[2], BLACK[3])
    Ease.grounds[main.bar] = false
    main.stripes = case:CreateTexture(nil, "ARTWORK")
    main.stripes:SetTexture(ART .. "e_stripes", "REPEAT", "REPEAT")
    main.stripes:SetTexCoord(0, 300 / 34, 0, 1)
    main.stripes:SetSize(300, 26)
    main.stripes:SetPoint("TOPLEFT", main.bar, "TOPLEFT")
    local cut = case:CreateMaskTexture()
    cut:SetTexture(ART .. "e_barmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    cut:SetAllPoints(main.stripes)
    main.stripes:AddMaskTexture(cut)
    main.stripes:Hide()
    main.slabs = {}
    for i = 1, MAX_SPOTS / COLS do
        local slab = Art(case, "BACKGROUND", "e_strip", i)
        slab:SetSize(292, 48)
        slab:SetVertexColor(BLACK[1], BLACK[2], BLACK[3])
        slab:SetPoint("TOPLEFT", bench, "TOPLEFT", 13 - (i - 1) * 8.93, -2 - (i - 1) * 42)
        main.slabs[i] = slab
        Ease.grounds[slab] = false
    end
end

local function StartDriver()
    local elapsed = 0
    driver = CreateFrame("Frame", nil, UIParent)
    driver:SetScript("OnUpdate", function(_, dt)
        if #tweens > 0 or #bits > 0 then Animate(dt) else clock = clock + dt end
        if not main:IsVisible() then return end
        for _, b in pairs(equipped) do Pixel.Fuse(b) end
        if db.motion then Idle(dt) end
        if Ease.more.Live then
            -- If the game ever refuses one of its pictures, the theme goes still and everything else carries on.
            local fine, why = pcall(Ease.more.Live, dt, db.motion)
            if not fine then
                Ease.more.Live = nil
                geterrorhandler()(why)
            end
        end
        Ease.Watch()
        elapsed = elapsed + dt
        if elapsed < .2 then return end
        elapsed = 0
        WatchWords()
        Ease.MiniWords()
        if HZ.fight ~= InFight() then Refresh() end -- no event comes when only the combat flag changes
        local now = GetTime()
        if not db.motion then
            for _, b in pairs(equipped) do DrawWipe(b) end
            for _, b in ipairs(spots) do if b.coolStart and b.id then DrawWipe(b) end end
        end
        for id, ends in pairs(coolEnds) do
            if now >= ends then Ready(id) end
        end
        if status.untilTime > 0 and now > status.untilTime then
            status.untilTime = 0
            Refresh()
        end
    end)
end

-- Lends the living themes what they draw on and ask about.
function Ease.Lend()
    if not Ease.more.Start then return end
    Ease.more.Start({
        equipped = equipped, main = main, case = case, mini = Ease.mini.art, behind = Pixel.behind, Skin = Skin, Pose = Pose, ItemIcon = ItemIcon,
        Theme = function() return T end,
        Clock = function() return clock end,
        Ground = function() return db.ground end,
        Folded = function() return db.mini == true end,
        Height = function() return main:GetHeight() + bench:GetHeight() end,
        SlotMask = function(b) return Mask(b.art, b.art, "slot") end,
        Cool = function(b) -- how much of a cooldown is left, 0 to 1
            if not b.coolStart or b.working or b.changing or not b.coolLength or b.coolLength <= 0 then return 0 end
            return Clamp((b.coolStart + b.coolLength - GetTime()) / b.coolLength)
        end,
        Spares = function()
            local list = {}
            for _, b in ipairs(spots) do if b.id and b:IsShown() and #list < 6 then table.insert(list, b.id) end end
            return list
        end,
    })
end

-- Anything but a trinket moves the panel: the open spaces, the title, the words and the buttons.
function Ease.Drag(f)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function()
        if db.locked then return Say("The panel is locked. Unlock it in settings.") end
        if InCombatLockdown() then return Say("The panel can't move in combat.") end
        GameTooltip:Hide()
        main.moving = true
        main:StartMoving()
    end)
    f:SetScript("OnDragStop", StopMoving)
end

-- Folded, only the two worn trinkets and Ranked are left. Nothing protected is
-- touched, so it folds in a fight too, and your keys keep working.
function Make.Mini()
    local mini = CreateFrame("Frame", "TrinketDeckMini", main)
    Ease.mini = mini
    mini:SetFrameLevel(main:GetFrameLevel())
    mini:Hide()
    local art = CreateFrame("Frame", nil, mini)
    art:SetFrameLevel(main:GetFrameLevel())
    art:SetAllPoints()
    Panel(art, false, true)
    mini.art = art
    Ease.Drag(mini)
    Skin(function()
        mini:ClearAllPoints()
        local inset = T == STYLES.strike and 0 or T == STYLES.rogue and 9 or -6 -- as wide as the open panel, so the corners stay clear of the padlocks
        mini:SetPoint("TOPLEFT", main, "TOPLEFT", inset, inset == 0 and -37 or -34)
        mini:SetPoint("BOTTOMRIGHT", main, "TOPRIGHT", -inset, -142)
        art:SetShown(T ~= STYLES.float)
        art.band:Hide()
        mini:EnableMouse(T ~= STYLES.float)
    end)
    -- What just happened, under the small panel, for as long as the big one shows it.
    local below = CreateFrame("Frame", nil, mini)
    below:SetPoint("TOPLEFT", main, "TOPLEFT", 18, -147)
    below:SetPoint("TOPRIGHT", main, "TOPRIGHT", -18, -147)
    below:SetHeight(30)
    mini.words = Text(below, 11, "label")
    mini.words:SetPoint("TOPLEFT")
    mini.words:SetPoint("TOPRIGHT")
    mini.words:SetWordWrap(true)
    mini.words:SetMaxLines(2)
    mini.words:SetJustifyH("CENTER")
    mini.words:SetJustifyV("TOP")
    mini.words.lines = 2

    local fold = CreateFrame("Button", "TrinketDeckFold", main)
    Ease.fold = fold
    fold:SetFrameLevel(main:GetFrameLevel() + 16)
    fold:SetSize(40, 14)
    fold:SetPoint("CENTER", main, "TOP", 0, -127)
    fold:RegisterForClicks("AnyUp")
    fold.arrow = Art(fold, "ARTWORK", "chevron")
    fold.arrow:SetPoint("CENTER")
    fold.arrow:SetSize(13, 13)
    fold.arrow:SetAlpha(.8)
    Skin(function() fold.arrow:SetVertexColor(unpack(IVORY)) end)
    Ease.Drag(fold)
    fold:SetScript("OnClick", function(self)
        if sim then return Say("Finish or stop the demo first.", GOLD) end
        Click(db.mini == true)
        Ease.Fold(not db.mini)
        self:GetScript("OnEnter")(self)
    end)
    fold:SetScript("OnEnter", function(self)
        self.arrow:SetAlpha(1)
        Ease.Tip(self)
        GameTooltip:SetText(db.mini and "Show everything" or "Make it small")
        Hint(GameTooltip, db.mini and "Click: your other trinkets, profiles and settings come back" or "Click: only the two you're wearing and Ranked. Keys and profiles keep working")
        GameTooltip:Show()
    end)
    fold:SetScript("OnLeave", function(self) self.arrow:SetAlpha(.8); GameTooltip:Hide() end)
end

function Ease.Fold(on)
    db.mini = on == true
    if on then
        Ease.EndRename(false)
        if binding then SetBinding(false) end
        options:Hide()
    end
    for _, f in ipairs({ case, bench, main.grab, main.gear, main.help }) do f:SetShown(not db.mini) end
    for _, b in ipairs(setButtons) do b:SetShown(not db.mini) end
    Ease.mini:SetShown(db.mini)
    Ease.fold.arrow:SetRotation(math.rad(db.mini and -90 or 90))
    -- Only what shows has to stay on the screen.
    if not InCombatLockdown() then main:SetClampRectInsets(0, 0, db.mini and -34 or 0, db.mini and 45 or 0) end
    Ease.MiniWords()
    if db.mini and Moving() then
        Tween(Ease.mini, "come", .25, function(k) Ease.mini:SetAlpha(EaseOut(k)) end)
    elseif Moving() then
        for _, f in ipairs({ case, bench }) do Tween(f, "style", .25, function(k) f:SetAlpha(EaseOut(k)) end) end
    end
end

function Ease.MiniWords()
    if not db.mini then return end
    local words = Ease.mini.words
    words:SetText(status.untilTime > 0 and status:GetText() or "")
    words:SetTextColor(unpack(IVORY))
end

function Make.All()
    CreateFont("TrinketDeckCountBig")
    CreateFont("TrinketDeckCount")
    T = STYLES[db.style]
    main = CreateFrame("Frame", "TrinketDeckFrame", UIParent)
    main:SetSize(T.main[1], T.main[2])
    main:SetMovable(true)
    Boxes[main] = function() return T == STYLES.rogue and 15 or 0 end
    main:SetClampedToScreen(true)

    bench = CreateFrame("Frame", nil, main)
    bench:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, 0)
    bench:SetPoint("TOPRIGHT", main, "BOTTOMRIGHT", 0, 0)
    bench:SetHeight(80)
    case = CreateFrame("Frame", nil, main)
    case:SetPoint("TOPLEFT", main)
    case:SetPoint("BOTTOMRIGHT", bench)
    case:SetFrameLevel(main:GetFrameLevel())
    Panel(case, true)
    fx = CreateFrame("Frame", nil, main)
    fx:SetAllPoints()
    fx:SetFrameStrata("HIGH")
    fx.spare = {}
    -- Above the trinkets and their padlocks, below the title, Ranked and the profiles.
    Pixel.behind = CreateFrame("Frame", nil, main)
    Pixel.behind:SetAllPoints()
    Pixel.behind:SetFrameLevel(main:GetFrameLevel() + 14)
    Pixel.behind.spare = {}

    Make.Slabs()

    local grab = CreateFrame("Frame", nil, main)
    main.grab = grab
    grab:EnableMouse(true)
    Ease.Drag(grab)
    Ease.Drag(case)
    Make.Mini()
    grab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Trinket Helper")
        Hint(GameTooltip, db.locked and "Locked in place. Unlock it in settings." or "Drag to move")
        GameTooltip:Show()
    end)
    grab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local words = CreateFrame("Frame", nil, grab)
    words:SetFrameLevel(main:GetFrameLevel() + 16)
    words:EnableMouse(false)
    main.title = Text(words, 14, "bold")
    main.title.plain = ""
    -- A soft light behind the name and a fine line under it, thin at both ends.
    main.title.glow = Art(words, "BACKGROUND", "F_mote")
    main.title.glow:SetPoint("CENTER", main.title)
    main.title.glow:SetSize(150, 34)
    main.title.glow:SetBlendMode("ADD")
    main.title.glow:SetAlpha(.2)
    main.title.line = Art(words, "ARTWORK", "F_mote")
    main.title.line:SetPoint("CENTER", main.title, "CENTER", 0, -12)
    main.title.line:SetSize(132, 3)
    main.title.line:SetAlpha(.75)

    local gear = CreateFrame("Button", nil, main)
    main.gear = gear
    gear:SetFrameLevel(main:GetFrameLevel() + 17) -- over the title's drag area
    gear.cog = Art(gear, "ARTWORK", "gear32")
    gear.cog:SetAllPoints()
    Skin(function() gear.cog:SetVertexColor(unpack(T == STYLES.rogue and { .72, .74, .62 } or IVORY)) end)
    gear.dot = Art(gear, "OVERLAY", "dot") -- there's a newer version
    gear.dot:SetPoint("CENTER", gear, "TOPRIGHT", 0, 0)
    gear.dot:SetSize(13, 13)
    gear.dot:Hide()
    gear:SetScript("OnClick", ToggleOptions)
    gear:SetScript("OnEnter", function(self)
        gear.turning = db.motion
        Ease.Tip(self)
        GameTooltip:SetText("Settings")
        Hint(GameTooltip, "Theme, background, stealth and mount swaps, keys, size, demo")
        if Ease.News.Out() then GameTooltip:AddLine("Version " .. Ease.News.Out() .. " is out. How to update is in here.", 1, .82, .4, true) end
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() gear.turning = false; GameTooltip:Hide() end)

    -- The way to the demo. It glows until you've been there once.
    local help = CreateFrame("Button", "TrinketDeckHelp", main)
    main.help = help
    help:SetFrameLevel(main:GetFrameLevel() + 17)
    help:RegisterForClicks("AnyUp")
    help.rim = Art(help, "ARTWORK") -- circle and question mark in one small picture
    help.rim:SetPoint("CENTER")
    help.halo = Art(help, "BACKGROUND", "F_mote")
    help.halo:SetPoint("CENTER")
    help.halo:SetSize(36, 36)
    help.halo:SetBlendMode("ADD")
    help.halo:Hide()
    Skin(function()
        local c = T == STYLES.rogue and { .72, .74, .62 } or IVORY
        help:SetSize(T.gear[3] + 2, T.gear[3] + 2)
        help:ClearAllPoints()
        help:SetPoint("CENTER", main, "TOP", -81, T.title[3] - 8)
        help.rim:SetSize(T.gear[3] + 4, T.gear[3] + 4)
        help.rim:SetVertexColor(unpack(c))
        help.rim:SetTexture(ART .. "h_" .. T.bold:gsub("%.ttf$", ""))
        help.halo:SetVertexColor(unpack(T.fine and T.slot.wait or T == STYLES.strike and RED or T == STYLES.rogue and GREEN or TEAL))
    end)
    help:SetScript("OnClick", function(self)
        SetPanelShown(true)
        StartPractice()
        Ease.Reread(self)
    end)
    help:SetScript("OnEnter", function(self)
        self.rim:SetAlpha(1)
        Ease.Tip(self)
        GameTooltip:SetText(sim and "Stop the demo" or "How it works")
        Hint(GameTooltip, sim and "Click: your own trinkets come straight back" or "Click: try everything with pretend trinkets and a pretend boss")
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function(self) self.rim:SetAlpha(.85); GameTooltip:Hide() end)
    help.rim:SetAlpha(.85)

    rankButton = CreateFrame("Button", "TrinketDeckRanked", main)
    rankButton:SetFrameLevel(main:GetFrameLevel() + 16)
    rankButton:RegisterForClicks("AnyUp")
    rankButton.label = Text(rankButton, 14, "bold")
    rankButton.state = Text(rankButton, 11, "bold")
    -- Under it: which trinket is next, and the way to the list.
    local order = CreateFrame("Button", "TrinketDeckOrder", main)
    main.order = order
    order:SetFrameLevel(main:GetFrameLevel() + 16)
    order:SetSize(90, 26)
    order:RegisterForClicks("AnyUp")
    order.label = Text(order, 10)
    order.pic = CreateFrame("Frame", nil, order)
    order.pic:SetSize(20, 20)
    order.pic:EnableMouse(false)
    order.icon = order.pic:CreateTexture(nil, "ARTWORK")
    order.icon:SetAllPoints()
    order.icon:AddMaskTexture(Mask(order.pic, order.pic, "spot"))
    order.rim = Art(order.pic, "OVERLAY")
    order.rim:SetPoint("CENTER")
    order.rim:SetSize(20 * (1 + BLEED * 2), 20 * (1 + BLEED * 2))
    order:SetScript("OnClick", function(self, button)
        if not BindingClick(self, button) then Ease.OpenRanks() end
    end)
    Help(order, function(_, tip)
        tip:SetText("Set the order")
        if order.id then tip:AddLine("Next: " .. ItemName(order.id), 1, 1, 1) end
        Hint(tip, "Click: choose which trinkets Ranked wears, best first")
    end)
    Skin(function()
        order:ClearAllPoints()
        order:SetPoint("TOPLEFT", T.rank[1], T.rank[2] - T.rank[4])
        order.rim:SetTexture(ART .. (T.spot.rim or T.spot.lit) .. "_s")
        order.rim:SetVertexColor(unpack(T.spot.tint or { 1, 1, 1 }))
        order.icon:SetTexCoord(.07, .93, .07 + (T.spot.crop or 0), .93 - (T.spot.crop or 0))
        order.id = false
    end)
    main.drop = Art(rankButton, "ARTWORK", "d_drop")
    main.drop:SetSize(15, 15)
    main.drop:SetPoint("RIGHT", rankButton.label, "LEFT", -2, 1)
    Skin(function()
        main.drop:SetShown(T == STYLES.rogue)
        rankButton.label:ClearAllPoints()
        rankButton.label:SetPoint("CENTER", T == STYLES.rogue and 6 or 0, 9)
        rankButton.state:ClearAllPoints()
        rankButton.state:SetPoint("CENTER", 0, -10)
    end)
    rankButton:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if button == "RightButton" then return ToggleRanks() end
        SetRanked(not char.ranked)
        Click(char.ranked)
        if char.ranked and #char.rank == 0 and not ranks:IsShown() then ToggleRanks() end
        RefreshRanks()
    end)
    Help(rankButton, function(_, tip)
        tip:SetText("Ranked Trinket Swap")
        tip:AddLine("Wears your best trinkets that are ready. Use one and the next takes its place, then the better one comes back when it's ready.", 1, 1, 1, true)
        Hint(tip, "Left-click: turn on or off")
        Hint(tip, "Right-click: set the order")
    end)

    Make.Equipped(TOP)
    Make.Equipped(BOTTOM)
    for i = 1, 6 do Make.Set(i) end
    for i = 1, MAX_SPOTS do Make.Spot(i) end
    status = Text(bench, 11)
    status:SetWordWrap(true)
    status:SetMaxLines(2)
    status:SetJustifyV("TOP")
    status.lines = 2
    status.untilTime = 0

    keyCatcher = CreateFrame("Frame", nil, UIParent)
    keyCatcher:SetFrameStrata("DIALOG")
    keyCatcher:EnableKeyboard(true)
    keyCatcher:Hide()
    keyCatcher:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then return SetBinding(false) end
        if key:find("SHIFT") or key:find("CTRL") or key:find("ALT") or key == "UNKNOWN" then return end
        if hovered and hovered:GetName() then BindKey(hovered, WithModifiers(key)) end
    end)

    Pixel.BuildDrag()
    Make.Options()
    Make.Ranks()
    Make.Tip()
    Make.Foes()
    Make.Minimap()
    Ease.Lend()
    -- Esc closes these two like any other window in the game.
    if UISpecialFrames then
        for _, name in ipairs({ "TrinketDeckOptions", "TrinketDeckRanks", "TrinketHelperTip", "TrinketHelperFoes" }) do table.insert(UISpecialFrames, name) end
    end
    ApplyLayout()
    main:SetShown(db.shown)
    StartDriver() -- first, so windows can still open if drawing the panel ever fails
    for _, f in ipairs({ rankButton, main.order, main.help, main.gear }) do Ease.Drag(f) end
    for _, b in ipairs(setButtons) do Ease.Drag(b) end
    ApplyStyle(db.style)
    Ease.Fold(db.mini)
end

---------------------------------------------------------------- refresh

local function RefreshCooldowns()
    for slot, b in pairs(equipped) do
        if sim then
            local cool = sim.cool[Worn(slot)]
            SetCooldown(b, cool and cool[1] or 0, cool and cool[2] or 0)
        else
            SetCooldown(b, GetInventoryItemCooldown("player", slot))
        end
    end
    for _, b in ipairs(spots) do
        if b.id then
            local home = bags[b.id]
            if sim then
                local cool = sim.cool[b.id]
                SetCooldown(b, cool and cool[1] or 0, cool and cool[2] or 0)
            elseif home then
                SetCooldown(b, C_Container.GetContainerItemCooldown(home.bag, home.slot))
            else
                SetCooldown(b, GetInventoryItemCooldown("player", Worn(TOP) == b.id and TOP or BOTTOM))
            end
        end
    end
end

do -- HORIZON: the file was at Lua's limit of 200 locals; this block gives one back
local wasFight
Refresh = function()
    if not main or not status or not ranks then return end
    local fight = InFight()
    HZ.fight = fight
    Ease.Title()
    if wasFight ~= fight then
        if wasFight ~= nil then T.moves.fight(fight) end
        wasFight = fight
    end
    local strike, rogue = T == STYLES.strike, T == STYLES.rogue
    main.bar:SetShown(strike)
    main.stripes:SetShown(strike and fight)
    case.stitch:SetVertexColor(unpack(rogue and fight and GREEN or { .56, .61, .44 }))

    local changes
    for slot, b in pairs(equipped) do
        local id = Worn(slot)
        b.icon:SetTexture(ItemIcon(id))
        b.icon:SetShown(id ~= nil)
        b.key:SetText(KeyLabel(b:GetName()))
        if b.shownId ~= nil and b.shownId ~= (id or 0) then
            changes = changes or {}
            table.insert(changes, { b, b.shownId ~= 0 and b.shownId or nil, id })
        end
        b.shownId = id or 0
        local locked = Locked(slot) ~= nil
        local held = char.ranked and hold[slot] and Managed(slot) and hold[slot].id == id
        local waiting = queue[slot]
        b.tag:SetText(not T.slot.tag and (held and "Held" or "") or locked and "Locked" or held and "Held" or slot == TOP and "Top" or "Bottom")
        b.held:SetShown(held and not locked or false)
        if not T.slot.tag then -- "Held" stands above the key, if there is one
            b.tag:ClearAllPoints()
            b.tag:SetPoint("BOTTOM", 0, KeyLabel(b:GetName()) ~= "" and 20 or 4)
        end
        b.tagBar:SetShown(T.slot.tag or false)
        b.tagBar:SetVertexColor(unpack(locked and WHITE or BLACK))
        b.tag:SetTextColor(unpack(T.slot.tag and locked and BLACK or IVORY))
        if waiting then b.next.icon:SetTexture(ItemIcon(waiting)) end
        if b.waitingId ~= (waiting or false) or b.gripped ~= locked then
            local arrived = waiting and b.waitingId ~= waiting
            b.waitingId = waiting or false
            b.next:SetShown(waiting ~= nil)
            Light(b, waiting and T.slot.wait or locked and (T.slot.locked or WHITE) or nil)
            if arrived then
                local n = b.next
                n.arriving = true
                Tween(n, "arrive", .4, function(k)
                    if k == 1 then n.arriving = false end
                    n.scale = strike and 1 or T.fine and .55 + .45 * EaseOut(k) or Spring(k)
                    n.dx = strike and 70 * (1 - EaseOut(k)) or 0
                    Pose(n)
                end)
            end
        end
        if b.gripped ~= locked then
            local first = b.gripped == nil
            b.gripped = locked
            b.lock.art:SetTexture(ART .. (locked and "lockon32" or "lockoff32"))
            if locked and not first then T.moves.lock(b) end
        end
        b.lock.art:SetAlpha(locked and 1 or T.fine and .5 or .72)
        b.lock.art:SetVertexColor(unpack(rogue and locked and GREEN or T.fine and locked and T.slot.wait or WHITE))
    end

    local count = math.min(#order, MAX_SPOTS)
    for i, b in ipairs(spots) do
        local id = i <= count and order[i] or nil
        b.id = id
        b:SetShown(id ~= nil)
        if id then
            local worn = (Worn(TOP) == id or Worn(BOTTOM) == id) and not bags[id]
            local waiting = queue[TOP] == id or queue[BOTTOM] == id
            b.icon:SetTexture(ItemIcon(id))
            b.icon:SetDesaturated(worn or false)
            b.icon:SetAlpha(worn and .25 or 1)
            b.base:SetAlpha(worn and T == STYLES.float and .35 or 1)
            b.key:SetText(KeyLabel(b:GetName()))
            local rank = char.ranked and RankOf(id) or nil
            b.rank:SetText(rank or "")
            b.rank:SetAlpha(worn and .55 or 1)
            b.badge:SetShown(rank ~= nil and T.badge ~= nil)
            Ease.FitKey(b)
            if waiting ~= (b.waiting or false) then Light(b, waiting and T.spot.wait or nil) end
        end
    end
    local rows = math.max(1, math.ceil(count / COLS))
    bench:SetHeight(-T.bench.y + rows * T.bench.py + T.bench.tail)
    for i, slab in ipairs(main.slabs) do slab:SetShown(strike and i <= rows) end

    rankButton.label:SetText("Ranked")
    rankButton.state:SetText(char.ranked and (char.auto and "Auto" or "On") or "Off")
    rankButton.state:SetTextColor(unpack(char.ranked and (rogue and GREEN or T.fine and T.slot.wait or TEAL) or GREY))
    -- The best one that's ready and not on yet.
    local upNext
    if char.ranked then
        for _, id in ipairs(HZ.List()) do
            if not upNext and Owned(id) and Worn(TOP) ~= id and Worn(BOTTOM) ~= id and select(2, CooldownOf(id)) <= EQUIP_LOCK and not HZ.Resting(id) then upNext = id end
        end
    end
    if main.order.id ~= (upNext or nil) then
        local o = main.order
        o.id = upNext
        o.label:SetText(upNext and "Next" or "Set order")
        o.label:SetTextColor(unpack(GREY))
        o.label:ClearAllPoints()
        o.label:SetPoint("CENTER", upNext and -14 or 0, 0)
        o.pic:SetShown(upNext ~= nil)
        o.pic:ClearAllPoints()
        o.pic:SetPoint("LEFT", o.label, "RIGHT", 6, 0)
        if upNext then o.icon:SetTexture(ItemIcon(upNext)) end
    end
    rankButton.label:SetTextColor(unpack(char.ranked and IVORY or GREY))
    rankButton:SetAlpha(char.ranked and 1 or .75)
    main.drop:SetVertexColor(unpack(char.ranked and GREEN or { .36, .38, .29 }))
    if not char.ranked or not db.motion then -- hang it up again: it may be halfway through a fall
        main.drop:SetAlpha(1)
        main.drop:SetPoint("RIGHT", rankButton.label, "LEFT", -2, 1)
    end
    RefreshRanks()

    for i, b in ipairs(setButtons) do
        local set = char.sets[i]
        b.label:SetText(SET_NAMES[i] or "Add profile")
        b.key:SetText(KeyLabel(b:GetName()))
        b.pen.art:SetShown(SET_NAMES[i] ~= nil)
        b.pen:EnableMouse(SET_NAMES[i] ~= nil)
        Ease.FitPair(b)
        local on = set ~= nil
        for _, slot in ipairs({ TOP, BOTTOM }) do
            if set and set[slot] and Worn(slot) ~= set[slot] then on = false end
        end
        Tone(b, on and "on" or "normal")
        b.label:SetAlpha(set and 1 or .6)
        if b.bare and on ~= b.wasOn then
            local target = on and 40 or 0
            local from = b.width
            b.under:Show()
            Tween(b, "under", .25, function(k)
                b.width = from + (target - from) * EaseOut(k)
                b.under:SetWidth(math.max(.1, b.width))
            end, function() b.under:SetShown(b.bare and b.width > 1) end)
        elseif not b.bare then
            b.under:Hide()
            b.width = 0
        end
        b.wasOn = b.bare and on or nil
    end

    if status.untilTime == 0 then
        if HasQueue() and not fight and not sim and HZ.Dead() then
            status:SetText("Lined up. Goes on when you're alive again.")
            status:SetTextColor(unpack(GOLD))
        elseif HasQueue() and (fight or HZ.Casting()) then -- or casting
            status:SetText(fight and WaitingText() or "Lined up. Goes on when your cast ends.")
            status:SetTextColor(unpack(GOLD))
        else
            local extra = next(bags) ~= nil
            status:SetText(extra and Ease.ClickText() or "No spare trinkets in your bags.")
            status:SetTextColor(unpack(GREY))
        end
    end
    RefreshCooldowns()
    for _, change in ipairs(changes or {}) do PlaySwap(change[1], change[2], change[3]) end
    Ease.KeepTip()
end
end

---------------------------------------------------------------- updates

-- An add-on can't go online, so it can't fetch its own update. What it can do is
-- ask the people around you: everyone who has Trinket Helper tells their guild and
-- group which version they run, and whoever has an older one hears about it.
Ease.News = { LINK = "www.curseforge.com/wow/addons/trinket-helper", PREFIX = "TrinketHelper", told = {} }
do
    local News = Ease.News
    local function Parts(text)
        if type(text) ~= "string" then return end
        local a, b, c = text:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
        if a then return tonumber(a), tonumber(b), tonumber(c) end
    end
    function News.Newer(one, two) -- is one newer than two?
        local a, b, c = Parts(one)
        local x, y, z = Parts(two)
        if not a or not x then return false end
        if a ~= x then return a > x end
        if b ~= y then return b > y end
        return c > z
    end
    function News.Mine()
        return C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("TrinketHelper", "Version") or "0.0.0"
    end
    -- The newest version heard of, if it's newer than yours.
    function News.Out()
        return db.newest and News.Newer(db.newest, News.Mine()) and db.newest or nil
    end
    local function Channels()
        local list = {}
        if IsInGuild and IsInGuild() then list[1] = "GUILD" end
        if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) then list[#list + 1] = "INSTANCE_CHAT"
        elseif IsInRaid and IsInRaid() then list[#list + 1] = "RAID"
        elseif IsInGroup and IsInGroup() then list[#list + 1] = "PARTY" end
        return list
    end
    -- At most once every ten minutes in each place, and never in a fight.
    function News.Tell()
        if InCombatLockdown() or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
        if C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return end
        for _, channel in ipairs(Channels()) do
            if GetTime() - (News.told[channel] or -999) > 600 then
                News.told[channel] = GetTime()
                C_ChatInfo.SendAddonMessage(News.PREFIX, News.Mine(), channel)
            end
        end
    end
    function News.Heard(prefix, text, channel)
        if issecretvalue and (issecretvalue(prefix) or issecretvalue(text)) then return end
        if prefix ~= News.PREFIX or not Parts(text) then return end
        local mine = News.Mine()
        if not News.Newer(mine, text) then News.told[channel or ""] = GetTime() end -- said already, no need to repeat it
        if News.Newer(mine, text) then
            -- Someone has an older one. Answer after a moment, unless it was just said.
            C_Timer.After(2 + math.random() * 6, News.Tell)
        elseif News.Newer(text, mine) and Parts(text) <= Parts(mine) + 1 and not (News.Out() and not News.Newer(text, db.newest)) then
            db.newest = text
            db.heard = time and time()
            News.Prompt()
            RefreshOptions()
        elseif text == db.newest then
            db.heard = time and time()
        end
    end
    -- Says it in chat, with words to click: once when you hear of it, and once each
    -- time you log in until you have it.
    function News.Prompt()
        if InFight() then return C_Timer.After(10, News.Prompt) end
        if not News.Out() or not DEFAULT_CHAT_FRAME then return end
        DEFAULT_CHAT_FRAME:AddMessage("|cffffd166Trinket Helper|r " .. News.Out()
            .. " is ready. |Haddon:TrinketHelper:update|h|cff8ce8b0[Click here to update]|r|h")
    end
    if hooksecurefunc and SetItemRef then
        hooksecurefunc("SetItemRef", function(link)
            if issecretvalue and issecretvalue(link) then return end
            if link == "addon:TrinketHelper:update" then News.ShowLink() end
        end)
    end
    function News.Start()
        -- Forget it once you have it, or when nobody has mentioned it for two weeks.
        if db.newest and (not News.Out() or time and db.heard and time() - db.heard > 14 * 86400) then db.newest = nil end
        if News.Out() then C_Timer.After(8, News.Prompt) end
        local mine, had = News.Mine(), db.version
        db.version = mine
        if had and News.Newer(mine, had) then C_Timer.After(4, function() News.Greet(had) end) end
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(News.PREFIX) end
        C_Timer.After(12, News.Tell)
    end
    -- What changed, one version to a page. It opens by itself once after an update,
    -- on everything that's new since the version you had.
    local GAP = { New = { .58, .93, .68 }, Changed = { .62, .8, 1 }, Fixed = { 1, .8, .5 } }
    local function BuildNotes()
        local box = CreateFrame("Frame", "TrinketHelperWhatsNew", UIParent)
        News.notes = box
        box:Hide()
        box:SetSize(404, 200)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetClampedToScreen(true)
        box:EnableMouse(true)
        box:SetMovable(true)
        box:RegisterForDrag("LeftButton")
        box:SetScript("OnDragStart", box.StartMoving)
        box:SetScript("OnDragStop", box.StopMovingOrSizing)
        box:SetPoint("CENTER", 0, 40)
        Ease.Panel(box)
        box.title = Ease.Text(box, 14, "bold")
        box.title:SetPoint("LEFT", box, "TOPLEFT", 26, -25)
        box.when = Ease.Text(box, 10, "window")
        box.when:SetPoint("RIGHT", box, "TOPRIGHT", -28, -25)
        box.lines = {}
        box.page = Ease.Text(box, 10, "window")
        box.page:SetPoint("BOTTOMLEFT", 26, 20)
        for i, name in ipairs({ "Newer", "Older", "Done" }) do
            local b = Ease.SmallButton(box, nil, 60, 20, "light")
            b:SetPoint("BOTTOMRIGHT", -23 - (3 - i) * 64, 15)
            b.label:ClearAllPoints()
            b.label:SetPoint("CENTER")
            b.label:SetText(name)
            b:SetScript("OnClick", function()
                Click(i < 3)
                if i == 3 then return box:Hide() end
                News.Page(box.at + (i == 1 and -1 or 1))
            end)
            box[name:lower()] = b
        end
        box:EnableMouseWheel(true)
        box:SetScript("OnMouseWheel", function(_, way) News.Page(box.at - way) end)
        if UISpecialFrames then table.insert(UISpecialFrames, "TrinketHelperWhatsNew") end -- Esc closes it
    end
    function News.Page(at)
        local box, all = News.notes, TrinketHelperNotes or {}
        if not all[at] then return end
        box.at = at
        local entry = all[at]
        Ease.Flare(box.title, entry[1]:find(" to ") and "Versions " .. entry[1] or "Version " .. entry[1], T.calm, T.fine and T.slot.wait or T.colors.gold)
        box.when:SetText(entry[2])
        box.when:SetTextColor(unpack(T == STYLES.strike and IVORY or GREY))
        box.page:SetText(at .. " of " .. #all .. ((News.fresh or 0) > 1 and ",  " .. News.fresh .. " new to you" or ""))
        box.page:SetTextColor(unpack(GREY))
        for _, f in ipairs(box.lines) do f:Hide(); f.dot:Hide() end
        local n, y = 0, -48
        local function Line(text, color, head)
            n = n + 1
            local f = box.lines[n]
            if not f then
                f = Ease.Text(box, 11, "window")
                f:SetWordWrap(true)
                f:SetJustifyH("LEFT")
                f:SetJustifyV("TOP")
                f.lines = 3
                f.dot = Art(box, "ARTWORK", "white")
                f.dot:SetSize(3, 3)
                f.dot:SetPoint("TOPLEFT", f, "TOPLEFT", -10, -6)
                box.lines[n] = f
            end
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", head and 26 or 40, y)
            f:SetWidth(head and 340 or 336)
            f:SetText(text)
            f:SetTextColor(color[1], color[2], color[3])
            f.dot:SetShown(not head)
            f.dot:SetVertexColor(color[1], color[2], color[3], .7)
            f:Show()
            y = y - math.max(f.size + 2, f:GetStringHeight()) - (head and 3 or 6)
        end
        for i = 3, #entry do
            if i > 3 then y = y - 5 end
            Line(entry[i][1], GAP[entry[i][1]] or IVORY, true)
            for k = 2, #entry[i] do Line(entry[i][k], IVORY) end
        end
        box:SetHeight(-y + 46)
        Tone(box.newer, all[at - 1] and "light" or "normal")
        Tone(box.older, all[at + 1] and "light" or "normal")
        box.newer.label:SetAlpha(all[at - 1] and 1 or .4)
        box.older.label:SetAlpha(all[at + 1] and 1 or .4)
    end
    function News.ShowNotes(at)
        if not News.notes then BuildNotes() end
        if at == nil and News.notes:IsShown() then return News.notes:Hide() end
        News.notes:SetScale(db.scale)
        News.Page(at or 1)
        News.notes:Show()
    end
    -- After an update. Someone who has only just installed it has nothing to catch up on.
    function News.Greet(from)
        if InFight() or sim then return C_Timer.After(10, function() News.Greet(from) end) end
        News.fresh = 0
        for i, entry in ipairs(TrinketHelperNotes or {}) do
            if News.Newer(entry[1]:match("[%d%.]+$"), from) then News.fresh = i end
        end
        News.ShowNotes(1)
    end
    -- How to update, and the link, ready to copy. The game won't let an add-on
    -- download anything, start a program or open a web page.
    function News.ShowLink()
        local box = News.box
        if not box then
            box = CreateFrame("Frame", "TrinketHelperLink", UIParent)
            News.box = box
            box:SetSize(338, 158)
            box:SetFrameStrata("FULLSCREEN_DIALOG")
            box:SetClampedToScreen(true)
            box:EnableMouse(true)
            box:SetPoint("CENTER", 0, 120)
            Ease.Panel(box)
            box.band:SetHeight(19)
            box.title = Ease.Text(box, 12, "bold")
            box.title:SetPoint("TOPLEFT", 24, -14)
            box.words = Ease.Text(box, 11, "window")
            box.words:SetPoint("TOPLEFT", 24, -36)
            box.words:SetText("1.  Exit the game.")
            box.step = Ease.Text(box, 11, "window")
            box.step:SetPoint("TOPLEFT", 24, -53)
            box.step:SetText("2.  In the CurseForge app, press Update.")
            box.other = Ease.Text(box, 11, "window")
            box.other:SetPoint("TOPLEFT", 24, -80)
            box.other:SetText("Its page. Ctrl+C copies the link.")
            box.link = CreateFrame("EditBox", nil, box)
            box.link:SetPoint("TOPLEFT", 24, -98)
            box.link:SetSize(290, 20)
            box.link:SetAutoFocus(false)
            local function Keep() -- it's only there to copy
                box.link:SetText("https://" .. News.LINK)
                box.link:HighlightText()
            end
            box.link:SetScript("OnTextChanged", function(_, typed) if typed then Keep() end end)
            box.link:SetScript("OnEscapePressed", function() box:Hide() end)
            box.link:SetScript("OnEnterPressed", function() box:Hide() end)
            box.Keep = Keep
            box.done = Ease.SmallButton(box, nil, 62, 20, "light")
            box.done:SetPoint("BOTTOMRIGHT", -23, 14)
            box.done.label:ClearAllPoints()
            box.done.label:SetPoint("CENTER")
            box.done.label:SetText("Done")
            box.done:SetScript("OnClick", function() Click(false); box:Hide() end)
        end
        box:SetScale(db.scale)
        box.title:SetText(News.Out() and "Version " .. News.Out() .. " is out" or "Get the newest version")
        box.title:SetTextColor(unpack(T.fine and T.slot.wait or T.colors.gold))
        for _, words in ipairs({ box.words, box.step, box.other }) do words:SetTextColor(unpack(IVORY)) end
        box.link:SetFont(box.words.file, box.words.size, "")
        box.link:SetTextColor(unpack(Ease.Accent()))
        box:Show()
        box.Keep()
        box.link:SetFocus()
    end
end

---------------------------------------------------------------- events

local events = CreateFrame("Frame")
local on = {}

function on.PLAYER_LOGIN()
    local used = TrinketHelperDB or TrinketDeckDB
    -- This add-on used to be called TrinketDeck. Settings from then move over once.
    TrinketHelperDB = TrinketHelperDB or type(TrinketDeckDB) == "table" and CopyTable(TrinketDeckDB) or {}
    TrinketHelperCharDB = TrinketHelperCharDB or type(TrinketDeckCharDB) == "table" and CopyTable(TrinketDeckCharDB) or {}
    db, char = TrinketHelperDB, TrinketHelperCharDB
    if used and not db.version then db.version = "0.10.1" end -- versions before this one didn't write it down
    for key, value in pairs({ scale = 1, ground = 1, sound = true, motion = true, tips = true, style = "rogue", locked = false, shown = true, angle = 3.6 }) do
        if db[key] == nil then db[key] = value end
    end
    -- Each character has its own theme, and starts on the one for its class.
    if not char.style and UnitClass then
        local _, class = UnitClass("player")
        for key, look in pairs(STYLES) do if look.class == class then char.style = key end end
    end
    db.style = STYLES[char.style] and char.style or STYLES[db.style] and db.style or "rogue"
    db.cant = db.cant or {} -- what single enemies turned out to be immune to
    db.pos = db.pos or { x = 0, y = -180 }
    char.order, char.sets, char.keys = char.order or {}, char.sets or {}, char.keys or {}
    char.rank = char.rank or {}
    char.keyItem = char.keyItem or {}
    char.names = char.names or {}
    C_Timer.After(3, function() Ease.AdoptKeys() end) -- once the bags have loaded
    for i, name in pairs(char.names or {}) do SET_NAMES[i] = name end
    char.lock = char.lock or {}
    char.rankSlots = char.rankSlots or "both"
    char.keep = char.keep or {}
    char.rankWait = nil -- one wait for everything, replaced by a time per trinket
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if char.lock[slot] == true then char.lock[slot] = Worn(slot) end -- older locks
    end
    Make.All()
    wasStealthed = IsStealthed()
    Scan()
    ApplyKeys()
    Refresh()
    -- Runs even while the panel is hidden, so ranked swaps keep working.
    Ease.News.Start()
    C_Timer.After(3, function() if sim then sim.rode = HZ.OnMount() else HZ.rode = HZ.Mounted() end end) -- once the bags have loaded
    C_Timer.NewTicker(.5, function()
        HZ.Ride()
        HZ.Watch()
        RankStep()
        if HasQueue() and not worker and not InFight() then StartWorker() end -- whatever event was missed
        RefreshRanks()
    end)
    for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_STEALTH",
        "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_ENTERING_WORLD",
        "PLAYER_TARGET_CHANGED", "GROUP_JOINED", "CHAT_MSG_ADDON", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_LOGOUT", "READY_CHECK" }) do
        events:RegisterEvent(event)
    end
    if events.RegisterUnitEvent then events:RegisterUnitEvent("UNIT_COMBAT", "target") else events:RegisterEvent("UNIT_COMBAT") end
end

function on.PLAYER_TARGET_CHANGED() TrinketHelperDamage.NewTarget(db.cant) end
function on.UNIT_COMBAT(unit, event, _, _, school)
    if unit == "target" and not sim then TrinketHelperDamage.Combat(event, school, db.cant) end
end

function on.PLAYER_REGEN_DISABLED()
    -- Runs just before the game locks the panel, so tidy up now.
    StopMoving()
    EndPractice("A real fight started, so the demo stopped.")
    if binding then SetBinding(false) end
    if Ease.News.notes then Ease.News.notes:Hide() end
    Ease.LeaveRename() -- so typing never gets in the way of a fight
    Refresh()
end

function on.PLAYER_REGEN_ENABLED()
    if layoutPending then ApplyLayout() end
    if stylePending then ApplyStyle(db.style) end
    if keysPending then ApplyKeys() end
    if shownPending then SetPanelShown(db.shown) end
    LeftCombat()
    -- The game can report combat for a beat longer, so keep checking briefly.
    if HasQueue() then C_Timer.After(.1, Go); C_Timer.After(.5, Go) end
end

function on.UPDATE_STEALTH()
    local now = IsStealthed()
    if now and not wasStealthed and char.stealthSet then WearSet(char.stealthSet, true) end
    -- Vanish got broken and the fight goes on, so the stealth pair no
    -- longer applies. Left in line, it went on after the fight and kept the
    -- "After combat" pair off.
    local set = not now and wasStealthed and InFight() and char.sets[char.stealthSet]
    if set then
        for _, slot in ipairs({ TOP, BOTTOM }) do
            if auto[slot] and not Locked(slot) and queue[slot] == set[slot] then ClearSlot(slot) end
        end
        Refresh()
    end
    wasStealthed = now
end

-- a reload or a disconnect mid-fight used to forget what you had
-- lined up, and which trinket you were holding on to against the ranking.
function on.PLAYER_LOGOUT()
    EndPractice("")
    local kept = { at = time(), next = {}, held = {} }
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and not auto[slot] then kept.next[slot] = queue[slot] end
        if hold[slot] then kept.held[slot] = hold[slot].id end
    end
    char.kept = (next(kept.next) or next(kept.held)) and kept or nil
end

function HZ.Restore()
    local kept = char.kept
    char.kept = nil
    if not kept then return end
    Scan()
    local fresh = time() - kept.at < 600 -- an old line-up would only surprise you
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id, held = fresh and kept.next[slot], kept.held[slot]
        if id and Owned(id) and Worn(slot) ~= id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            queue[slot], auto[slot] = id, nil
        end
        if held and Managed(slot) and (Worn(slot) == held or queue[slot] == held) then Hold(slot, held) end
    end
end

-- a ready check is the last moment to fix your trinkets.
function on.READY_CHECK()
    EndPractice("The demo stopped for a ready check.")
    if InFight() or HasQueue() or char.stealthSet and IsStealthed() then return end
    local text, button
    local which = IsInRaid and IsInRaid() and char.sets[5] and 5 or 2
    local set = not char.ranked and char.sets[which]
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = set and set[slot]
        if id and Worn(slot) ~= id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            text, button = "Ready check: your " .. SET_NAMES[which] .. " trinkets aren't on.", setButtons[which]
        end
    end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = not text and Worn(slot)
        local left = id and select(2, CooldownOf(id)) or 0
        if left > EQUIP_LOCK then
            text, button = "Ready check: " .. ItemName(id) .. " is ready in " .. TimeText(left) .. ".", equipped[slot]
        end
    end
    if not text then return end
    Say(text, GOLD)
    status.untilTime = GetTime() + 12
    for i = 0, 2 do -- the style's own "look here" move, three times
        Tween(button, "ready" .. i, .1, function() end, function() T.moves.ready(button, button.slot and button.h or T.sets.w * .8) end, i * .7)
    end
end

function on.PLAYER_EQUIPMENT_CHANGED(slot)
    HZ.NoticeOutside(slot)
    Go()
end
on.BAG_UPDATE_DELAYED = Go
function on.PLAYER_ENTERING_WORLD()
    HZ.NoteWorn()
    HZ.Restore()
    Go()
end
on.PLAYER_ALIVE = Go
function on.CHAT_MSG_ADDON(...) Ease.News.Heard(...) end
function on.GROUP_JOINED() C_Timer.After(5, Ease.News.Tell) end
on.PLAYER_UNGHOST = Go
on.BAG_UPDATE_COOLDOWN = RefreshCooldowns

events:SetScript("OnEvent", function(_, event, ...) on[event](...) end)
events:RegisterEvent("PLAYER_LOGIN")

SLASH_TRINKETDECK1 = "/trinketdeck"
SlashCmdList.TRINKETDECK = function() SetPanelShown(not db.shown) end
