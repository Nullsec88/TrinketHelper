-- Trinket Deck: a trinket manager for World of Warcraft: Forever.
-- Trinkets cannot be changed in combat. A pick made in combat waits, then goes
-- on as soon as combat drops (Vanish, Feign Death, or the end of the fight).

local TOP, BOTTOM = 13, 14
local SLOT_NAME = { [TOP] = "top", [BOTTOM] = "bottom" }
local MAX_SPOTS, COLS = 36, 6
local SET_NAMES = { "Opener", "Fight", "Escape" }
local ART = "Interface\\AddOns\\TrinketDeck\\art\\"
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
-- While you practise, sim stands in for your bags, worn slots and cooldowns, and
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
local Ease = {}             -- COMPASS: the helpers behind all six COMPASS changes

local HZ = {}               -- HORIZON: small helpers shared across sections
local Pixel = {} -- PIXEL: everything added sits in this one table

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
                bags[info.itemID] = { bag = bag, slot = slot, link = info.hyperlink,
                    icon = info.iconFileID, bound = info.isBound, locked = info.isLocked }
            end
        end
    end
    wipe(order)
    for _, id in ipairs(char.order) do
        if Owned(id) then table.insert(order, id) end
    end
    Ease.FollowKeys() -- COMPASS 2
end

-- COMPASS 2: a key belongs to a trinket, not to a place in the row. When the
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

-- COMPASS 2: keys set before this version pointed at a place. Give them to
-- whatever sits there now.
function Ease.AdoptKeys()
    for key, name in pairs(char.keys) do
        local id = order[tonumber(name:match("^TrinketDeckSpot(%d+)$")) or 0]
        if id and not char.keyItem[key] then char.keyItem[key] = id end
    end
end

-- COMPASS 2: names of keys, short enough for the corner of a tile.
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

-- COMPASS 2: a spare's key stays inside its tile and off its rank number.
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
    if GetCursorInfo() then return true end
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

-- HORIZON 2: what this add-on asked for lately, so a trinket put on any other
-- way (from the bags or the character window) can be told apart.
HZ.sent, HZ.lastWorn = {}, {}
function HZ.Sent(slot, id) HZ.sent[slot] = { id, GetTime() } end

-- HORIZON 3: nothing can be put on in the middle of a cast.
function HZ.Casting()
    if sim then return false end
    for _, info in ipairs({ UnitCastingInfo or false, UnitChannelInfo or false }) do
        local name = info and info("player")
        if issecretvalue and issecretvalue(name) then return false end
        if name then return true end
    end
    return false
end

local function HasQueue() return queue[TOP] ~= nil or queue[BOTTOM] ~= nil end

local function ClearSlot(slot) queue[slot], auto[slot] = nil, nil end
local function ClearQueue() wipe(queue); wipe(auto) end
local function HasManual()
    return (queue[TOP] and not auto[TOP]) or (queue[BOTTOM] and not auto[BOTTOM]) or false
end

local function FinishSlot(slot)
    local id = queue[slot]
    ClearSlot(slot)
    tries = 0
    Say(ItemName(id) .. " is on (" .. SLOT_NAME[slot] .. ").", TEAL)
    if char.bag then gathering, gatherSteps = true, 0 end
end

Process = function()
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and Worn(slot) == queue[slot] then FinishSlot(slot) end
    end
    if not HasQueue() or InFight() or UnitIsDeadOrGhost("player") then return end
    if HZ.Casting() then return end -- HORIZON 3: wait, and don't count it as a failed try

    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and not Owned(queue[slot]) then
            Say(ItemName(queue[slot]) .. " isn't in your bags.", GOLD)
            ClearSlot(slot)
        end
    end

    if sim then return sim.PutOn() end

    -- Trading places between the two worn slots comes first and goes alone.
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = queue[slot]
        if id and not bags[id] then
            if GetCursorInfo() or IsInventoryItemLocked(TOP) or IsInventoryItemLocked(BOTTOM) then return end
            tries = tries + 1
            HZ.Sent(slot, id) -- HORIZON 2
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
            HZ.Sent(slot, queue[slot]) -- HORIZON 2
            C_Item.EquipItemByName(home.link, slot)
            home.locked = true
            sent = true
            if home.bound == false then
                Say("Click Yes on the bind popup to finish.", GOLD)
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
                for _, word in ipairs({ "for", "lasts", "next" }) do
                    for n, unit in text:gmatch(word .. " (%d+) (%a+)") do
                        n = tonumber(n)
                        if unit:find("^min") then best = math.max(best, n * 60)
                        elseif unit:find("^sec") then best = math.max(best, n) end
                    end
                end
            end
        end
    end
    effectTimes[id] = best
    return best
end

local function KeepTime(id) return char.keep[id] or sim and 6 or EffectTime(id) end

local function RankOf(id)
    for i, ranked in ipairs(char.rank) do
        if ranked == id then return i end
    end
end

local function Managed(slot)
    return char.ranked and not Locked(slot) and (char.rankSlots == "both" or char.rankSlots == slot)
end

local function Hold(slot, id)
    hold[slot] = char.ranked and id and { id = id, start = (CooldownOf(id)) } or nil
end

-- HORIZON 2: with ranked on, a trinket you put on yourself outside this panel
-- counts as a hand pick. Before, ranked swap took it straight off again.
function HZ.NoticeOutside(changed)
    if sim then return end
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id, last, sent = Worn(slot), HZ.lastWorn[slot], HZ.sent[slot]
        if id and (changed == nil or changed == slot) then
            HZ.lastWorn[slot] = id
            local ours = queue[slot] == id or sent and sent[1] == id and GetTime() - sent[2] < 5
            local manual = queue[slot] and not auto[slot]
            if last and last ~= id and not ours and not manual and Managed(slot) and not (char.stealthSet and IsStealthed()) then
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

local function RankPaused() return char.stealthSet and IsStealthed() end

RankStep = function()
    if GetTime() < rankRetryAt then return end
    local fixed = false
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = Locked(slot)
        if id and Worn(slot) ~= id and queue[slot] ~= id then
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
        for _, id in ipairs(char.rank) do
            if #best == #free then break end
            if Owned(id) and not taken[id] then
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
    char.ranked = on
    wipe(hold)
    HZ.NoteWorn() -- HORIZON 2: what's on already isn't a hand pick
    rankRetryAt = 0
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if auto[slot] then ClearSlot(slot) end
    end
    if on and #char.rank == 0 then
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
        Pixel.Refuse(stuck) -- PIXEL 3
        return
    end
    for _, s in ipairs({ TOP, BOTTOM }) do
        if auto[s] then ClearSlot(s) end
    end
    tries = 0
    if queue[slot] == id or Worn(slot) == id then
        if queue[slot] then Say("Swap cancelled."); Click(false) end
        ClearSlot(slot)
        if Worn(slot) == id then Hold(slot, id) end
        Refresh()
        return
    end
    if queue[Other(slot)] == id then ClearSlot(Other(slot)) end
    queue[slot] = id
    char.before = nil -- COMPASS 3
    Hold(slot, id)
    Click(true)
    if InFight() then Say(WaitingText(), GOLD)
    elseif HZ.Casting() then Say("Lined up. Goes on when your cast ends.", GOLD) end -- HORIZON 3
    Go()
end

-- COMPASS 3: clicking a pair again takes it back. Lined up in a fight, it is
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
    if was[TOP] == Worn(TOP) and was[BOTTOM] == Worn(BOTTOM) then return end
    return was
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
    local back -- COMPASS 3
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
    local missing
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = set[slot]
        if back and Managed(slot) then
            hold[slot] = nil -- COMPASS 3: the ranking takes this slot back
        elseif id and not Owned(id) then
            missing = id
        elseif id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            if Worn(slot) ~= id then queue[slot], auto[slot] = id, byRule end
            if not byRule then Hold(slot, id) end
        end
    end
    if not byRule then Click(true) end
    -- COMPASS 3
    if back then
        char.before = nil
        if char.ranked then RankStep() end
    elseif HasQueue() then
        char.before = { pair = index, [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) }
    end
    if back and not missing and not InFight() then
        Say("Putting back what you wore before.", TEAL)
    elseif missing then
        Say(ItemName(missing) .. " isn't in your bags.", GOLD)
    elseif not HasQueue() then
        if not byRule then Say(SET_NAMES[index] .. " is already on.", TEAL) end
    elseif InFight() then
        Say(SET_NAMES[index] .. ": " .. WaitingText(), GOLD)
    end
    Go()
end

local function SaveSet(index)
    char.sets[index] = { [TOP] = Worn(TOP), [BOTTOM] = Worn(BOTTOM) }
    if not next(char.sets[index]) then
        char.sets[index] = nil
        Say("You aren't wearing any trinkets to save.", GOLD)
    else
        Say(SET_NAMES[index] .. " saved with what you're wearing.", TEAL)
        Click(true)
        Pixel.Saved(index) -- PIXEL 6
    end
    Refresh()
end

local function LeftCombat()
    RankStep()
    if not HasQueue() then
        if IsStealthed() and char.stealthSet then
            WearSet(char.stealthSet, true)
        elseif char.afterSet and not char.ranked then
            WearSet(char.afterSet, true)
        end
    end
    Go()
end

-- Ties a trinket to a slot, or frees it when slot is nil.
local function SetLock(id, slot)
    local old = LockedSlot(id)
    if old then char.lock[old] = nil; ClearSlot(old); hold[old] = nil end
    if slot then
        char.lock[slot] = id
        ClearSlot(slot)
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
    if id then return SetLock(id, nil) end
    if not Worn(slot) then return Say("There's no trinket there to lock.", GOLD) end
    SetLock(Worn(slot), slot)
end

---------------------------------------------------------------- styles

-- Every style shares the same buttons and rules. A style only says what they
-- look like, where they sit and how they move.
local T                -- the style in use
local STYLE_ORDER = { "float", "rogue", "strike" }
local BLEED = .16      -- tile art is this much bigger than the tile on each side

local STYLES = {
    float = {
        name = "No panel",
        text = "C_Text.ttf", bold = "C_Bold.ttf", grow = 2, outline = "OUTLINE",
        colors = { gold = { 1, .93, .62 }, teal = { .64, 1, .73 }, grey = { .95, .95, .95 }, ivory = { 1, 1, 1 }, fight = { 1, .55, .49 } },
        calm = { 1, 1, 1 },
        slot = { w = 80, h = 80, x = { 50, 142 }, y = -8, mask = "c_mask", base = "c_base", rim = "c_rim", lit = "c_lit",
            wait = { 1, 1, 1 }, lock = { "BOTTOMLEFT", 2, 2 }, next = { 34, 34, 9, 9 } },
        spot = { w = 36, h = 36, mask = "c_mask", base = "c_base", rim = "c_rim", lit = "c_lit", wait = { 1, 1, 1 }, hover = 1.18 },
        main = { 272, 142 }, bench = { x = 11, y = -4, px = 43, py = 43, lean = 0, tail = 40, foot = "CENTER", footY = 4 },
        title = { "TOP", -58, -120 }, rank = { 114, -118, 62, 20 }, gear = { 184, -119, 18 },
        sets = { { 6, -96 }, { 93, -96 }, { 180, -96 }, w = 86, h = 20, align = "CENTER" },
        button = { file = "c_btn", margin = 10 },
        row = { file = "c_btn", margin = 10, color = { .17, .15, .165 } },
        switch = { track = "c_pill", margin = 8, knob = "c_knob", w = 34, h = 16, kw = 18, kh = 18, on = { .3, .74, .45 }, off = { .36, .33, .35 }, knobOn = { 1, 1, 1 }, knobOff = { .86, .84, .85 } },
        tone = { normal = { { .25, .22, .24 }, { 1, 1, 1 } }, light = { { .38, .34, .37 }, { 1, 1, 1 } }, on = { { .3, .68, .42 }, { 1, 1, 1 } } },
        ring = "ring",
    },
    rogue = {
        name = "Rogue's kit",
        text = "D_Text.ttf", bold = "D_Bold.ttf", grow = 2,
        colors = { gold = { .74, .97, .27 }, teal = { .92, .95, .84 }, grey = { .81, .84, .7 }, ivory = { .92, .94, .85 }, fight = { .74, .97, .27 } },
        calm = { .92, .94, .85 },
        slot = { w = 70, h = 70, x = { 25, 105 }, y = -43, mask = "d_mask", base = "d_base", rim = "d_rim", lit = "d_lit",
            wait = { .72, .96, .24 }, locked = { .93, .95, .86 }, lock = { "TOPLEFT", -1, 1 }, next = { 34, 34, 4, -4 }, wipe = "d_wipe" },
        spot = { w = 36, h = 36, mask = "dp_mask", base = "dp_base", rim = "dp_rim", lit = "dp_lit", wait = { .72, .96, .24 }, hover = 1.08, wipe = "d_wipe" },
        main = { 284, 126 }, bench = { x = 21, y = -3, px = 41, py = 41, lean = 0, tail = 54, foot = "CENTER", footY = 2 },
        title = { "LEFT", 24, -20 }, rank = { 168, -18, 70, 20 }, gear = { 244, -19, 18 },
        sets = { { 185, -45 }, { 185, -70 }, { 185, -95 }, w = 78, h = 22, align = "LEFT", file = "d_arrow" },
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
        slot = { w = 86, h = 74, x = { 4, 88 }, y = -38, mask = "e_mask", base = "e_base", rim = "e_rim", lit = "e_lit", crop = .14,
            wait = { .93, .15, .25 }, locked = { 1, 1, 1 }, lock = { "TOPLEFT", 11, 3 }, next = { 40, 34, 9, 9, top = true }, wipe = "e_wipe", tag = true },
        spot = { w = 45, h = 36, mask = "e_mask", lit = "e_cell", wait = { 1, 1, 1 }, crop = .14, hover = 1.12, wipe = "e_wipe" },
        main = { 288, 120 }, bench = { x = 24, y = -6, px = 41.5, py = 42, lean = 8.93, tail = 42, foot = "LEFT", footY = 7 },
        title = { "LEFT", 26, -8 }, rank = { 172, -4, 80, 24 }, gear = { 258, -5, 18 },
        sets = { { 186, -40 }, { 181, -66 }, { 176, -92 }, w = 94, h = 22, align = "CENTER", file = "e_pair", extra = 3 },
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
        f.file, f.size, f.flags = ART .. (bold and T.bold or T.text), size + T.grow, flags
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
end

local function Panel(frame, mainPanel)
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
    Ease.grounds[solid], Ease.grounds[grain] = not mainPanel, not mainPanel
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
    Skin(function()
        local rogue = T == STYLES.rogue
        solid:SetShown(rogue or not mainPanel)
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
-- once and written down in TrinketDeckDB.misfits. The same watch runs in every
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
    local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("TrinketDeck", "Version") or "?"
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

local tweens, bits, spare = {}, {}, {}
local fx, driver
local clock = 0

local function Moving() return db.motion and main and main:IsVisible() end
local function EaseOut(k) return 1 - (1 - k) ^ 3 end
local function EaseBoth(k) return k * k * (3 - 2 * k) end
local function Spring(k) return 1 - math.cos(k * math.pi * 2.3) * math.exp(-4.6 * k) * (1 - k) end

-- Runs step(0..1) over some seconds. A new tween with the same key replaces the old.
local function Tween(owner, key, seconds, step, done, delay)
    for i = #tweens, 1, -1 do
        if tweens[i].owner == owner and tweens[i].key == key then table.remove(tweens, i) end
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
    if not Moving() or #bits > 160 then return end
    local t = table.remove(spare) or fx:CreateTexture(nil, "ARTWORK")
    t:SetTexture(ART .. o.art)
    t:SetVertexColor(o.c[1], o.c[2], o.c[3])
    t:SetAlpha(0)
    t:Show()
    o.t, o.tex = -(o.delay or 0), t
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
    Tween(b, "pop", seconds, function(k) curve(k); Pose(b) end)
end

local function Animate(dt)
    clock = clock + dt
    local running = {}
    for i, a in ipairs(tweens) do running[i] = a end
    for _, a in ipairs(running) do
        a.t = a.t + dt
        if a.t >= 0 then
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
            if f <= 0 then
                o.tex:Hide()
                o.tex:SetRotation(0)
                table.insert(spare, o.tex)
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
    for _, a in ipairs(running) do
        a.step(1)
        if a.done then a.done() end
    end
    for i = #bits, 1, -1 do
        bits[i].tex:Hide()
        bits[i].tex:SetRotation(0)
        table.insert(spare, bits[i].tex)
        table.remove(bits, i)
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
                    main.title:SetPoint("LEFT", main, "TOPLEFT", T.title[2] - 22 * (1 - EaseOut(k)), T.title[3] - 9)
                end)
            end
        end,
    },
}

-- Travelling pictures, used by the styles where a trinket visibly moves.
local flyers = {}
local function Fly(icon, from, to, big, small, seconds, curve, hop, landed)
    local x1, y1 = from:GetCenter()
    local x2, y2 = to:GetCenter()
    if not Moving() or not x1 or not x2 then return landed() end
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
            f.shade:SetTexture(ART .. (T.spot.base or T.slot.base))
            f.lit:SetTexture(ART .. T.spot.lit)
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
    local moves = MOVES[db.style]
    b.landing = (b.landing or 0) + 1
    local mine = b.landing
    local function Land()
        if b.landing ~= mine then return end
        b.icon:SetAlpha(1)
        moves.land(b)
    end
    if not new then b.icon:SetAlpha(1) return end -- PIXEL 5: an emptied slot mustn't stay invisible
    -- PIXEL 5: when the two worn trinkets trade places, they cross over.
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
        Pixel.row = nil -- PIXEL 4: rows glide only while you watch
    end)
end

---------------------------------------------------------------- tiles

local function KeyLabel(name)
    for key, target in pairs(char.keys) do
        if target == name then
            if Ease.ShortKey(key) then return Ease.ShortKey(key) end -- COMPASS 2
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
        for part, file in pairs({ base = look.base or false, rim = look.rim or false, lit = look.lit }) do
            b[part]:SetTexture(file and ART .. file or nil)
        end
        local crop = look.crop or 0
        b.icon:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        b.cooldown:SetSwipeTexture(ART .. look.mask)
        b.cooldown:SetDrawSwipe(not look.wipe)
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
        b.keyState = nil -- COMPASS 2
        b.key:SetPoint(kind == "slot" and "BOTTOM" or "TOPRIGHT", kind == "slot" and 0 or -2, kind == "slot" and (T.slot.tag and 18 or 6) or -1)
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
        if Worn(b.slot) == id then MOVES[db.style].ready(b, b.h) end
    end
    local b = SpotOf(id)
    if b then MOVES[db.style].ready(b, b.h) end
end

local function WatchCooldown(b, start, duration)
    local id = b.slot and Worn(b.slot) or b.id
    if not id then return end
    if start and duration and duration > EQUIP_LOCK then
        if b.slot and not coolEnds[id] and GetTime() - start < 1.5 then MOVES[db.style].use(b) end
        coolEnds[id] = start + duration
    end
end

local function DrawWipe(b)
    local start, duration = b.coolStart, b.coolLength
    local left = start and (start + duration - GetTime()) / duration or 0
    if not T[b.kind].wipe or left <= 0 or not b:IsShown() or b.working then -- PIXEL 1
        b.wipe:Hide()
        return
    end
    local w, h = b.art:GetSize()
    left = math.min(1, left)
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

-- COMPASS 4: help opens beside the panel, level with what you point at, so it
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

-- COMPASS 3: one trinket in the help, with its picture.
function Ease.TipItem(tip, label, id)
    local words = label .. ": " .. (id and "|T" .. ItemIcon(id) .. ":18:18:0:0:64:64:5:59:5:59|t " or "") .. ItemName(id)
    if id and not Owned(id) then tip:AddLine(words .. " (not with you)", 1, .5, .4) else tip:AddLine(words, 1, 1, 1) end
end

-- COMPASS 3: after a click the help says what the next click does.
function Ease.Retip(b)
    if hovered ~= b or binding or b.described then return end
    Ease.Tip(b)
    b.help(b, GameTooltip)
    GameTooltip:Show()
end

---------------------------------------------------------------- pixel

-- PIXEL 1: while a trinket's effect runs, its outline burns down like a fuse
-- with the seconds left on it. The dark cooldown only covers it afterwards.
Pixel.glow = { float = { .45, 1, .66 }, rogue = { 1, .47, .3 }, strike = { 1, .85, .16 } }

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

-- PIXEL 2: a picture that follows the mouse while you drag, and an outline on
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
        d.shade:SetTexture(ART .. (T.spot.base or T.slot.base))
        d.lit:SetTexture(ART .. T.spot.lit)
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

-- PIXEL 4: rows of the ranked list glide to their new places.
function Pixel.PlaceRow(row, shift)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 22, -72 - (row.index - 1) * 26 + shift)
end

function Pixel.Glide()
    local before, now = Pixel.row, {}
    for i, id in ipairs(char.rank) do now[id] = i end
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

-- PIXEL 6: saving a pair sends both pictures into its button, so you see which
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
    b.help = build -- COMPASS 3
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
        if sim.sample and sim.sample[id] then Hint(GameTooltip, "A sample for the practice fight. You don't own it.") end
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

---------------------------------------------------------------- practice fight

do -- keeps these names out of the file's 200
-- Real trinkets, so the pictures are real. The names are only for the first
-- moments, before the game has loaded them.
local SAMPLES = {
    { 2820, "Nifty Stopwatch" }, { 11819, "Second Wind" }, { 1404, "Tidal Charm" },
    { 13213, "Smolderweb's Eye" }, { 11811, "Smoking Heart of the Mountain" },
    { 4381, "Minor Recombobulator" }, { 11122, "Carrot on a Stick" },
    { 744, "Thunderbrew's Boot Flask" }, { 10418, "Glimmering Mithril Insignia" },
}
local PRACTICE_SIZE, PRACTICE_COOL = 8, 45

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
    if not sim then return end
    char, sim = sim.char, nil
    ClearTimings()
    Say(why or "Practice over. Your own trinkets are back.", TEAL)
    Refresh()
    Go()
end

StartPractice = function()
    if sim then return EndPractice() end
    if InFight() then return Say("Already in a fight.") end
    if binding then SetBinding(false) end
    if HasQueue() then return Say("A swap is still going on. Try again in a moment.", GOLD) end
    local mine = { fight = true, worn = {}, bag = {}, cool = {}, names = {}, char = char, PutOn = SimPutOn, Use = SimUse }
    -- Your own trinkets first, then samples until there's enough to play with.
    Scan()
    local all = {}
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if Worn(slot) then table.insert(all, Worn(slot)) end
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
    local sets = {}
    for i, first in ipairs({ 3, 1, 5 }) do
        sets[i] = char.sets[i] or { [TOP] = all[first], [BOTTOM] = all[first + 1] }
    end
    char = { order = CopyTable(all), rank = { unpack(all, 1, 6) }, sets = CopyTable(sets), keys = char.keys, keyItem = char.keyItem, names = char.names,
        lock = {}, keep = {}, rankSlots = "both", ranked = false }
    sim = mine
    gathering = false
    ClearTimings()

    local function At(seconds, step)
        C_Timer.After(seconds, function() if sim == mine then step() end end)
    end
    local function Phase(fight, seconds)
        mine.fight, mine.ends = fight, GetTime() + seconds
    end
    -- First fight: line one up by hand.
    Phase(true, 10)
    Say("You're in a fight. Click a trinket to line it up.", GOLD)
    At(4, function()
        if HasQueue() then return end
        Pick(sim.bag[1], TOP)
        Say("Like this. It goes on when combat drops.", GOLD)
    end)
    At(10, function() Phase(false, 7); LeftCombat() end)
    -- Second fight: let the ranking do it.
    At(14, function() SetRanked(true) end)
    At(17, function()
        Phase(true, 10)
        Say("Second fight, with Ranked on.", GOLD)
        Refresh()
    end)
    At(19.5, function()
        for _, id in ipairs(char.rank) do
            local slot = Worn(TOP) == id and TOP or Worn(BOTTOM) == id and BOTTOM
            if slot and select(2, CooldownOf(id)) == 0 then
                SimUse(slot)
                return Say("Your best trinket was used. The next one lines up.", GOLD)
            end
        end
    end)
    At(27, function() Phase(false, 13); LeftCombat() end)
    At(31, function() Say("The best one comes back as soon as it's ready.", GOLD) end)
    At(40, function() EndPractice() end)
    Refresh()
end

end

---------------------------------------------------------------- keys

local function BindKey(target, key)
    for old, name in pairs(char.keys) do
        if name == target:GetName() then char.keys[old], char.keyItem[old] = nil, nil end -- COMPASS 2
    end
    if key then
        local replaced = GetBindingAction(key)
        char.keys[key] = target:GetName()
        char.keyItem[key] = target.kind == "spot" and target.id or nil -- COMPASS 2
        if replaced and replaced ~= "" then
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

-- COMPASS 1: point at a spare or a pair and the worn slots show it, see-through,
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
    local other = Worn(Other(slot)) == id and Worn(slot) or nil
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
    -- COMPASS 6: the window rejoins the panel once the mouse has left it.
    if Ease.pinned and not options:IsMouseOver() then Ease.Unpin() end
end

-- COMPASS 1: the help on a spare says what is true right now.
function Ease.SpotTip(tip, id)
    local slot = Worn(TOP) == id and TOP or Worn(BOTTOM) == id and BOTTOM
    if slot then tip:AddLine("On now, " .. SLOT_NAME[slot] .. " slot", 1, 1, 1) end
    if LockedSlot(id) then
        Hint(tip, "Locked in place. Click its padlock to unlock")
    elseif Locked(TOP) and Locked(BOTTOM) then
        Hint(tip, "Both slots are locked. Click a padlock to free one")
    elseif Locked(TOP) or Locked(BOTTOM) then
        Hint(tip, "Click: " .. SLOT_NAME[Locked(TOP) and BOTTOM or TOP] .. " slot (the other is locked)")
    else
        Hint(tip, "Click: top slot.  Shift-click: bottom slot")
    end
end

function Make.Equipped(slot)
    local b = CreateFrame("Button", slot == TOP and "TrinketDeckTop" or "TrinketDeckBottom", main,
        "SecureActionButtonTemplate")
    b.slot = slot
    DressIcon(b, "slot")
    Ease.BuildAim(b) -- COMPASS 1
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
        b.next.shade:SetTexture(ART .. T.slot.base)
        b.next.lit:SetTexture(ART .. (T == STYLES.strike and "e_cell" or T.slot.lit))
        local lit = T == STYLES.strike and WHITE or T.slot.wait
        b.next.lit:SetVertexColor(lit[1], lit[2], lit[3])
        local crop = T.slot.crop or 0
        b.next.icon:SetTexCoord(.07, .93, .07 + crop, .93 - crop)
        b.next:SetSize(n[1], n[2])
        b.next.w, b.next.h, b.next.scale, b.next.dx, b.next.dy = n[1], n[2], 1, 0, 0
        Pose(b.next)
        b.next:ClearAllPoints()
        local corner = T == STYLES.rogue and "BOTTOMRIGHT" or "TOPRIGHT"
        b.next:SetPoint(corner, n[3], n[4])
    end)
    Pixel.BuildFuse(b) -- PIXEL 1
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
        if auto[slot] and char.ranked then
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
        Hint(GameTooltip, auto[slot] and char.ranked and "Picked by ranked swap.  Right-click: description"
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
    lock.art = Art(lock, "ARTWORK", "lockoff")
    lock.art:SetPoint("CENTER")
    lock.art:SetSize(20, 20)
    Skin(function()
        lock:ClearAllPoints()
        lock:SetPoint(T.slot.lock[1], T.slot.lock[2], T.slot.lock[3])
    end)
    lock:RegisterForClicks("AnyUp")
    lock:SetScript("OnClick", function() ToggleLock(slot) end)
    lock:SetScript("OnEnter", function(self)
        lock.art:SetSize(23, 23)
        Ease.Tip(self)
        GameTooltip:SetText(Locked(slot) and "Locked" or "Unlocked")
        Hint(GameTooltip, Locked(slot) and "Click: unlock, so this trinket can be swapped again"
            or "Click: keep this trinket in this slot, no matter the ranking or pair")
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
        Pick(self.id, Ease.SlotFor(self.id, button == "LeftButton" and IsShiftKeyDown() and BOTTOM or TOP)) -- COMPASS 1
        Ease.Retip(self)
    end)
    b:SetScript("OnDragStart", function(self) -- PIXEL 2
        Pixel.Lift(self, self.id, function()
            for slot, worn in pairs(equipped) do
                if worn:IsMouseOver() then return worn, (Locked(slot) or LockedSlot(self.id)) and "no" or nil end
            end
            local spot = SpotUnderMouse()
            return spot ~= self and spot or nil
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        Pixel.Drop(equipped[TOP]:IsMouseOver() or equipped[BOTTOM]:IsMouseOver() or SpotUnderMouse() ~= nil) -- PIXEL 2
        -- Dropped on a worn trinket, it takes that slot. On another spare, they trade places.
        for slot, worn in pairs(equipped) do
            if worn:IsMouseOver() then return Pick(self.id, slot) end
        end
        local target = SpotUnderMouse()
        if not target or target == self then return end
        local from, to
        for i, id in ipairs(char.order) do
            if id == self.id then from = i elseif id == target.id then to = i end
        end
        if from and to then
            char.order[from], char.order[to] = char.order[to], char.order[from]
            Scan()
            Refresh()
        end
    end)
    Help(b, function(self, tip)
        tip:SetText(ItemName(self.id))
        Ease.SpotTip(tip, self.id) -- COMPASS 1
        Hint(tip, "Drag: onto a slot, or to a new place here.  Right-click: description")
    end)
    b:Hide()
    spots[index] = b
end

local function SmallButton(parent, name, width, height, tone)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(width, height)
    Boxes[b] = 3
    b.back = Art(b, "BACKGROUND")
    b.back:SetAllPoints()
    b.shine = Art(b, "HIGHLIGHT")
    b.shine:SetAllPoints()
    b.shine:SetBlendMode("ADD")
    b.shine:SetVertexColor(1, 1, 1, .16)
    b.label = Text(b, 11, name and "bold" or "window")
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
    b.key = Text(b, 8, "label")
    b.key:SetPoint("LEFT", b.label, "RIGHT", 4, 0)
    -- Shown under the pair you're wearing, in the style that has no buttons.
    b.under = Art(b, "ARTWORK", "white")
    b.under:SetHeight(2)
    b.under:SetPoint("BOTTOM", 0, 0)
    Skin(function()
        local look = T.sets
        b.bare = T == STYLES.float
        b.w, b.fitState = look.w, nil -- COMPASS 5
        b:SetSize(look.w, look.h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", look[index][1], look[index][2])
        b.label:ClearAllPoints()
        b.label:SetPoint(look.align, look.align == "LEFT" and 10 or 0, 0)
        for _, t in ipairs({ b.back, b.shine }) do
            if look.file then
                t:SetTexture(ART .. look.file)
                t:ClearTextureSlice()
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
    b.pair = index -- COMPASS 1
    b:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if button == "LeftButton" then
            WearSet(index)
            Ease.Retip(self) -- COMPASS 3
        elseif button == "RightButton" and IsControlKeyDown() then
            Ease.Rename(index) -- COMPASS 5
        elseif button == "RightButton" then
            if char.sets[index] and not IsShiftKeyDown() then
                Say("Hold Shift and right-click to save over " .. SET_NAMES[index] .. ".", GOLD)
            else
                SaveSet(index)
            end
        end
    end)
    Help(b, function(_, tip)
        tip:SetText(SET_NAMES[index] .. " pair")
        local set = char.sets[index]
        if set then
            -- COMPASS 3: pictures, what's missing, and what a click does right now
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
                Hint(tip, "Left-click: put both on (waits if you're in combat). Click again to go back")
            end
            Hint(tip, "Shift + right-click: save what you're wearing over it")
        else
            Hint(tip, "Right-click: save the two trinkets you're wearing now")
        end
        Hint(tip, "Ctrl + right-click: rename") -- COMPASS 5
    end)
    setButtons[index] = b
end

-- COMPASS 5: pairs can carry your own names. The box opens right on the button.
Ease.PAIR_NAMES = { unpack(SET_NAMES) }
-- A name and its key share the button, smaller if they must.
function Ease.FitPair(b)
    local f, key = b.label, b.key
    local keyed = (key:GetText() or "") ~= "" -- the game gives nil, not "", for no words
    local state = (f:GetText() or "") .. "/" .. (key:GetText() or "") .. "/" .. db.style
    if b.fitState == state then return end
    b.fitState = state
    local size, room = f.size, b.w - (T.sets.align == "LEFT" and 18 or 6)
    f:SetFont(f.file, size, f.flags)
    while size > 7 and f:GetUnboundedStringWidth() + (keyed and key:GetUnboundedStringWidth() + 4 or 0) > room do
        size = size - 1
        f:SetFont(f.file, size, f.flags)
    end
end
function Ease.EndRename(keep)
    local box = Ease.box
    if not box or not box:IsShown() then return end
    local i = box.index
    box:Hide()
    box:ClearFocus()
    if keep then
        local name = (box:GetText() or ""):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
        -- Very wide letters: only as many as fit on a button and in the settings.
        local f = setButtons[i].label
        f:SetFont(f.file, f.size, f.flags)
        while name ~= "" do
            f:SetText(name)
            if f:GetUnboundedStringWidth() <= 66 then break end
            name = name:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
        end
        setButtons[i].fitState = nil
        char.names = char.names or {}
        char.names[i] = name ~= "" and name or nil
        SET_NAMES[i] = char.names[i] or Ease.PAIR_NAMES[i]
        Say(name ~= "" and "Renamed to " .. name .. "." or "Back to its first name, " .. SET_NAMES[i] .. ".", TEAL)
        Click(true)
        RefreshOptions()
    end
    setButtons[i].label:Show()
    setButtons[i].key:Show()
    Refresh()
end
function Ease.Rename(index)
    if InCombatLockdown() then return Say("Pairs can't be renamed in combat.", GOLD) end
    Ease.EndRename(true)
    local box = Ease.box
    if not box then
        box = CreateFrame("EditBox", nil, main)
        Ease.box = box
        box:Hide()
        box:SetAutoFocus(false)
        box:SetMaxLetters(9)
        box.back = Art(box, "BACKGROUND", "white")
        box.back:SetAllPoints()
        box.under = Art(box, "ARTWORK", "white")
        box.under:SetHeight(2)
        box.under:SetPoint("BOTTOMLEFT")
        box.under:SetPoint("BOTTOMRIGHT")
        box:SetScript("OnEnterPressed", function() Ease.EndRename(true) end)
        box:SetScript("OnEscapePressed", function() Ease.EndRename(false) end)
        box:SetScript("OnEditFocusLost", function() Ease.EndRename(true) end)
        box:SetScript("OnHide", function() Ease.EndRename(false) end)
    end
    local b = setButtons[index]
    box.index = index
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
    box:Show()
    box:SetFocus()
    box:HighlightText()
    GameTooltip:Hide()
    Say("Type a name, then press Enter. Esc leaves it as it was.", GOLD)
end

local function SetName(index) return index and SET_NAMES[index] or "Off" end
-- COMPASS 6: NextSet became Ease.StepSet, which also freed a local (the file is at its limit of 200).

-- COMPASS 6
function Ease.StepSet(index, back)
    index = back and (index or #SET_NAMES + 1) - 1 or not back and (index or 0) + 1
    return SET_NAMES[index] and index or nil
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

function Make.Options()
    options = CreateFrame("Frame", "TrinketDeckOptions", UIParent)
    options:SetSize(272, 250)
    options:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    options:SetFrameStrata("DIALOG")
    options:SetClampedToScreen(true)
    options:EnableMouse(true)
    Panel(options)
    options:Hide()
    AddOpening(options)
    local title = Text(options, 14, "bold")
    title:SetPoint("LEFT", options, "TOPLEFT", 26, -25)
    title:SetText("Trinket Deck settings")
    options.rows = {}
    -- The three looks, side by side.
    options.styles = {}
    for i, key in ipairs(STYLE_ORDER) do
        local b = SmallButton(options, "TrinketDeckStyle" .. i, 74, 24)
        b:SetPoint("TOPLEFT", 22 + (i - 1) * 77, -45)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(STYLES[key].name)
        b.style = key
        b:SetScript("OnClick", function() Click(true); ApplyStyle(key) end)
        b:SetScript("OnEnter", function(self)
            Ease.Tip(self)
            GameTooltip:SetText("Style: " .. STYLES[key].name)
            GameTooltip:AddLine("Changes the look and the animations. Everything works the same.", .58, .93, .68, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        options.styles[i] = b
    end
    local y = -76
    -- With isOn, the row shows a switch. Without it, its value and an arrow.
    local row -- COMPASS 6: the row being clicked
    local function Row(name, value, help, onClick, isOn)
        local b = SettingRow(options, 228, 24)
        b:SetPoint("TOPLEFT", 22, y)
        y = y - 27
        b.name:SetText(name)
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
        -- COMPASS 6: right-click goes back a step, and the help keeps up with the value.
        local function Explain(self)
            Ease.Tip(self)
            GameTooltip:SetText(b.getLabel())
            GameTooltip:AddLine(help, .58, .93, .68, true)
            if not isOn then GameTooltip:AddLine("Click: next.  Right-click: back", .58, .93, .68, true) end
            GameTooltip:Show()
        end
        b:SetScript("OnClick", function(self, button)
            row = self
            onClick(button == "RightButton")
            Click(true); RefreshOptions(); Refresh(); Explain(self)
        end)
        b:SetScript("OnEnter", Explain)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(options.rows, b)
    end
    Row("When I stealth, wear", function() return SetName(char.stealthSet) end,
        "Puts this pair on every time you go into stealth. After a Vanish it goes on once combat drops. A trinket you picked yourself always wins. Ranked swap pauses until you leave stealth.",
        function(back) char.stealthSet = Ease.StepSet(char.stealthSet, back) end)
    Row("After combat, wear", function() return SetName(char.afterSet) end,
        "Puts this pair back on when a fight ends, so you're ready for the next one. Not used while Ranked is on.",
        function(back) char.afterSet = Ease.StepSet(char.afterSet, back) end)
    Row("Keep spares in", function()
        return (not char.bag and "Any bag" or char.bag == 0 and "Backpack" or "Bag " .. char.bag)
    end, "Moves your spare trinkets into one bag, and returns them there after each swap. Bag 1 is the one next to your backpack.",
        function(back)
            repeat
                local at = (char.bag or -1) + (back and -1 or 1) -- COMPASS 6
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
                    if char.bag == chosen then gathering, gatherSteps = true, 0; StartWorker() end
                end)
            end
        end)
    Row("Size", function() return math.floor(db.scale * 100 + .5) .. "%" end,
        "Makes the whole panel bigger or smaller, from 80% to 150%.",
        function(back)
            -- COMPASS 6: this row stays under the mouse while everything resizes.
            local x, y = row:GetCenter()
            local was = db.scale
            if back then db.scale = was <= .85 and 1.5 or was - .1 else db.scale = was >= 1.45 and .8 or was + .1 end
            ApplyLayout()
            Ease.Pin(row, x * was, y * was)
        end)
    Row("Background", function() return T == STYLES.float and "None" or math.floor(db.ground * 100 + .5) .. "%" end,
        "How solid the panel's background is, from 100% down to 0%. Settings and the ranked list stop at 60%, so you can still read them. The No panel style has no background to fade.",
        function(back)
            if T == STYLES.float then return Say("No panel has no background to fade.") end
            local at = math.floor(db.ground * 10 + .5) + (back and 1 or -1)
            db.ground = (at < 0 and 10 or at > 10 and 0 or at) / 10
            Ease.Fade()
        end)
    Row("Lock panel in place", function() return db.locked and "On" or "Off" end,
        "Stops the panel being dragged by accident. To move it, turn this off and drag the title.",
        function() db.locked = not db.locked end, function() return db.locked end)
    Row("Sounds", function() return db.sound and "On" or "Off" end,
        "Small click sounds when you line up or cancel a swap.",
        function() db.sound = not db.sound end, function() return db.sound end)
    Row("Animations", function() return db.motion and "On" or "Off" end,
        "Swaps, splashes, slashes and everything else that moves. Turn this off for a still panel.",
        function() db.motion = not db.motion; if not db.motion then StopMotion() end end, function() return db.motion end)
    -- Things to do, rather than things to set, are real buttons.
    y = y - 5
    local function Action(x, label, help, onClick)
        local b = SmallButton(options, nil, 111, 26, "light")
        b:SetPoint("TOPLEFT", x, y)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.getLabel = label
        b.action = true
        b:SetScript("OnClick", function() onClick(); Click(true); RefreshOptions(); Refresh() end)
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
        "Click this, point at any trinket or pair, and press the key you want. Keys on spare trinkets put them in the top slot, and stay with that trinket if it moves. Click again or press Esc when you're done.",
        function() SetBinding(not binding) end)
    Action(139, function() return sim and "Stop practice" or "Practice fight" end,
        "Two pretend fights in 40 seconds, with sample trinkets added to yours. Click trinkets, pairs and Ranked to try them. Nothing real is swapped or used, and your lists come back as they were.",
        function() SetPanelShown(true); StartPractice() end)
    y = y - 28
    CloseButton(options, function()
        if binding then SetBinding(false) end
        options:Hide()
    end)
    options:SetHeight(-y + 24)
end

RefreshOptions = function()
    if not options then return end
    for _, b in ipairs(options.rows) do
        if b.action then
            b.label:SetText(b.getLabel())
            Tone(b, binding and b == options.rows[#options.rows - 1] and "on" or "light")
        elseif b.switch then
            b.switch.Set(b.isOn())
        else
            local value = b.getValue()
            b.value:SetText(value)
            b.value:SetTextColor(unpack(value == "Off" and GREY or GOLD))
        end
    end
    for _, b in ipairs(options.styles) do Tone(b, b.style == db.style and "on" or "normal") end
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

function Ease.Unpin() -- COMPASS 6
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
        GameTooltip:AddLine(text, .58, .93, .68, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Make.RankRow(i)
    local row = SmallButton(ranks, nil, 400, 24)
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
        b:SetScript("OnClick", function(_, button) onClick(button); RanksChanged() end)
        return b
    end
    row.up = Small("Up", 24, -58, function() Pixel.moved = char.rank[i]; MoveRank(i, i - 1) end) -- PIXEL 4
    row.down = Small("Dn", 24, -32, function() Pixel.moved = char.rank[i]; MoveRank(i, i + 1) end) -- PIXEL 4
    row.remove = Small("X", 24, -4, function() table.remove(char.rank, i) end)
    row.lock = Small("Lock", 40, -86, function()
        local id = char.rank[i]
        local slot = LockedSlot(id)
        SetLock(id, not slot and TOP or slot == TOP and BOTTOM or nil)
    end)
    row.keep = Small("", 44, -130, function(button)
        local id = char.rank[i]
        if IsShiftKeyDown() then
            char.keep[id] = nil
        else
            char.keep[id] = math.min(120, math.max(0, KeepTime(id) + (button == "RightButton" and -5 or 5)))
        end
    end)
    RowHelp(row.lock, function()
        local slot = LockedSlot(char.rank[i])
        return slot and "Locked in the " .. SLOT_NAME[slot] .. " slot" or "Not locked"
    end, "Click to change: top slot, bottom slot, or not locked. A locked trinket goes in that slot and is never swapped out, even on cooldown.")
    RowHelp(row.keep, function()
        local id = char.rank[i]
        return "Keep on after use: " .. KeepTime(id) .. " sec" .. (char.keep[id] and " (set by you)" or " (from its description)")
    end, "After you use this trinket, it stays on this long so its effect isn't cut short. Left-click adds 5 seconds, right-click takes 5 off, Shift-click goes back to the time in its description.")
    RowHelp(row.up, "Move up", "Higher trinkets are worn first.")
    RowHelp(row.down, "Move down", "Higher trinkets are worn first.")
    RowHelp(row.remove, "Take off the list", "Ranked swap will ignore this trinket.")
    RowHelp(row, function() return "Rank " .. i .. ": " .. ItemName(char.rank[i]) end,
        "Drag it onto another row to move it, or use Up and Dn. Right-click: description")
    row:HookScript("OnLeave", function(self) self.described = false end)
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then Describe(self, char.rank[i]) end
    end)
    row:RegisterForDrag("LeftButton")
    local function RowUnderMouse()
        for _, other in ipairs(ranks.rows) do
            if other ~= row and other:IsShown() and other:IsMouseOver() then
                return other, other.index < i and "above" or "below"
            end
        end
    end
    row:SetScript("OnDragStart", function(self) Pixel.Lift(self, char.rank[i], RowUnderMouse) end) -- PIXEL 2
    row:SetScript("OnDragStop", function(self)
        Pixel.Drop(RowUnderMouse() ~= nil) -- PIXEL 2
        for _, other in ipairs(ranks.rows) do
            if other ~= self and other:IsShown() and other:IsMouseOver() then
                Pixel.moved = char.rank[i] -- PIXEL 4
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
        GameTooltip:Hide()
        RanksChanged()
    end)
    -- PIXEL 5: SetScript would throw away the hover growth DressIcon hooked on.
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
    ranks:SetSize(444, 200)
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
    sub:SetText("Your best ready trinkets go on. Swaps wait for combat to end.")
    for i = 1, MAX_RANKS do Make.RankRow(i) end
    ranks.keepTitle = Text(ranks, 11, "window")
    ranks.keepTitle:SetPoint("BOTTOM", ranks, "TOPLEFT", 270, -71) -- PIXEL 4: same place, but not tied to a row that moves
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
    power:SetScript("OnClick", function() SetRanked(not char.ranked); Click(char.ranked); RefreshRanks() end)
    RowHelp(power, function() return "Ranked swap: " .. (char.ranked and "On" or "Off") end,
        "When you use a trinket, the next ready one goes on. The better one comes back when it's ready again. If they're all down, your highest ranked go on. Swaps wait for combat to drop.")
    local where = SettingRow(ranks, 252, 30)
    ranks.where = where
    where:EnableMouse(false)
    where.name:SetText("Swaps in")
    ranks.picks = {}
    for i, choice in ipairs({ { "both", "Both" }, { TOP, "Top" }, { BOTTOM, "Bottom" } }) do
        local b = SmallButton(where, nil, 56, 21, "light")
        b:SetPoint("RIGHT", -6 - (3 - i) * 58, 0)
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
    Pixel.Glide() -- PIXEL 4
    for i, row in ipairs(ranks.rows) do
        local id = char.rank[i]
        row:SetShown(id ~= nil)
        if id then
            row.icon:SetTexture(ItemIcon(id))
            row.label:SetText(ItemName(id))
            row.up:SetAlpha(i > 1 and 1 or .3)
            row.down:SetAlpha(i < #char.rank and 1 or .3)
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
    ranks.keepTitle:SetShown(#char.rank > 0)
    local y = -72 - #char.rank * 26 - 4
    ranks.addTitle:ClearAllPoints()
    ranks.addTitle:SetPoint("TOPLEFT", 23, y)
    ranks.addTitle:SetText(#char.rank == 0 and "Click your best trinket first, then the next:" or "Click to add:")
    y = y - 16
    local n = 0
    for _, id in ipairs(order) do
        if not RankOf(id) and n < MAX_SPOTS then
            n = n + 1
            local b = ranks.adds[n]
            b.id = id
            b.icon:SetTexture(ItemIcon(id))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 23 + ((n - 1) % 12) * 33, y - math.floor((n - 1) / 12) * 32)
            b:Show()
        end
    end
    for i = n + 1, MAX_SPOTS do ranks.adds[i].id = nil; ranks.adds[i]:Hide() end
    y = y - math.ceil(n / 12) * 32 - 6
    ranks.power:ClearAllPoints()
    ranks.power:SetPoint("TOPLEFT", 22, y)
    ranks.power.switch.Set(char.ranked)
    ranks.where:ClearAllPoints()
    ranks.where:SetPoint("TOPLEFT", 170, y)
    ranks.where:SetAlpha(char.ranked and 1 or .55)
    for _, b in ipairs(ranks.picks) do Tone(b, b.choice == char.rankSlots and "on" or "light") end
    ranks:SetHeight(-y + 56)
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

local function ToggleOptions()
    if options:IsShown() and binding then SetBinding(false) end
    ranks:Hide()
    PlaceBeside(options)
    options:SetShown(not options:IsShown())
    RefreshOptions()
end

ApplyLayout = function()
    if InCombatLockdown() then layoutPending = true return end
    layoutPending = false
    main:SetScale(db.scale)
    options:SetScale(db.scale)
    ranks:SetScale(db.scale)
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
        GameTooltip:SetText("Trinket Deck")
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
    if InCombatLockdown() then
        stylePending = true
        RefreshOptions()
        return Say("The new style goes on when combat ends.", GOLD)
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
    main:EnableMouse(T ~= STYLES.float)
    bench:EnableMouse(T ~= STYLES.float)
    for slot, b in pairs(equipped) do
        Resize(b, T.slot.w, T.slot.h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", T.slot.x[slot == TOP and 1 or 2], T.slot.y)
        b.waitingId = false
        b.icon:SetAlpha(1)
    end
    local look = T.bench
    for i, b in ipairs(spots) do
        local row = math.floor((i - 1) / COLS)
        Resize(b, T.spot.w, T.spot.h)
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
    main.gear:SetPoint("TOPLEFT", T.gear[1], T.gear[2])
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
            Tween(b, "restyle", .15, function() end, function() MOVES[db.style].ready(b, b.h) end, i * .08)
        end
    end
end

-- The parts that keep moving on their own: floating, dripping, stripes, throbs.
local function Idle(dt)
    local wave = math.sin(clock * 7)
    for slot, b in pairs(equipped) do
        if T == STYLES.float then
            b.dy = math.sin(clock * .9 + (slot == TOP and 0 or 1.7)) * 2.4
            Pose(b)
        end
        if b.next:IsShown() then
            -- PIXEL 5: leave its size alone until it has finished arriving.
            if T == STYLES.float then b.next.dy = 2 + 2.5 * wave
            elseif not b.next.arriving then b.next.scale = 1.03 + .05 * wave end
            Pose(b.next)
            if T == STYLES.rogue and not b.gripped then b.lit:SetAlpha(.72 + .28 * wave) end
        end
        DrawWipe(b)
    end
    for _, b in ipairs(spots) do if b.coolStart and b.id then DrawWipe(b) end end
    if T == STYLES.rogue and char.ranked then
        local k = clock % 1.9 / 1.9
        local fall = k < .6 and 0 or (k - .6) / .4
        main.drop:SetPoint("CENTER", rankButton, "LEFT", 6, 1 - 9 * fall * fall)
        main.drop:SetAlpha(1 - fall)
    end
    if main.stripes:IsShown() then
        local shift = -clock * 1.6 % 1
        main.stripes:SetTexCoord(shift, shift + 276 / 34, 0, 1)
    end
    if main.gear.turning then
        main.gear.angle = (main.gear.angle or 0) - 3 * dt -- PIXEL 5: same speed at any frame rate
        main.gear.cog:SetRotation(main.gear.angle)
    end
end

function Make.Slabs()
    -- Strike's slanted header, with stripes that run while you fight, and the
    -- slabs its pockets sit on. One slab per row, each stepping left.
    main.bar = Art(case, "BORDER", "e_bar", 2)
    main.bar:SetSize(279, 29)
    main.bar:SetPoint("TOPLEFT", 8, -4)
    main.bar:SetVertexColor(BLACK[1], BLACK[2], BLACK[3])
    Ease.grounds[main.bar] = false
    main.stripes = case:CreateTexture(nil, "ARTWORK")
    main.stripes:SetTexture(ART .. "e_stripes", "REPEAT", "REPEAT")
    main.stripes:SetTexCoord(0, 276 / 34, 0, 1)
    main.stripes:SetSize(276, 26)
    main.stripes:SetPoint("TOPLEFT", main.bar, "TOPLEFT")
    local cut = case:CreateMaskTexture()
    cut:SetTexture(ART .. "e_barmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    cut:SetAllPoints(main.stripes)
    main.stripes:AddMaskTexture(cut)
    main.stripes:Hide()
    main.slabs = {}
    for i = 1, MAX_SPOTS / COLS do
        local slab = Art(case, "BACKGROUND", "e_strip", i)
        slab:SetSize(272, 48)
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
        for _, b in pairs(equipped) do Pixel.Fuse(b) end -- PIXEL 1
        if db.motion then Idle(dt) end
        Ease.Watch() -- COMPASS 1
        elapsed = elapsed + dt
        if elapsed < .2 then return end
        elapsed = 0
        WatchWords()
        local now = GetTime()
        if not db.motion then
            for _, b in pairs(equipped) do DrawWipe(b) end
            for _, b in ipairs(spots) do if b.coolStart and b.id then DrawWipe(b) end end
        end
        for id, ends in pairs(coolEnds) do
            if now >= ends then Ready(id) end
        end
        if sim then
            main.title:SetText((sim.fight and "Practice " or "Safe ") .. math.max(0, math.ceil(sim.ends - now)))
        end
        if status.untilTime > 0 and now > status.untilTime then
            status.untilTime = 0
            Refresh()
        end
    end)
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

    Make.Slabs()

    local grab = CreateFrame("Frame", nil, main)
    main.grab = grab
    grab:EnableMouse(true)
    grab:RegisterForDrag("LeftButton")
    grab:SetScript("OnDragStart", function()
        if db.locked then return Say("The panel is locked. Unlock it in settings.") end
        if InCombatLockdown() then return Say("The panel can't move in combat.") end
        main.moving = true
        main:StartMoving()
    end)
    grab:SetScript("OnDragStop", StopMoving)
    grab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Trinket Deck")
        Hint(GameTooltip, db.locked and "Locked in place. Unlock it in settings." or "Drag to move")
        GameTooltip:Show()
    end)
    grab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    main.title = Text(grab, 13, "bold")

    local gear = CreateFrame("Button", nil, main)
    main.gear = gear
    gear.cog = Art(gear, "ARTWORK", "gear")
    gear.cog:SetAllPoints()
    Skin(function() gear.cog:SetVertexColor(unpack(T == STYLES.rogue and { .72, .74, .62 } or IVORY)) end)
    gear:SetScript("OnClick", ToggleOptions)
    gear:SetScript("OnEnter", function(self)
        gear.turning = db.motion
        Ease.Tip(self)
        GameTooltip:SetText("Settings")
        Hint(GameTooltip, "Style, background, stealth swaps, keys, trinket bag, practice, size")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() gear.turning = false; GameTooltip:Hide() end)

    rankButton = CreateFrame("Button", "TrinketDeckRanked", main)
    rankButton:RegisterForClicks("AnyUp")
    rankButton.label = Text(rankButton, 11, "bold")
    main.drop = Art(rankButton, "ARTWORK", "d_drop")
    main.drop:SetSize(15, 15)
    main.drop:SetPoint("CENTER", rankButton, "LEFT", 6, 1)
    Skin(function()
        main.drop:SetShown(T == STYLES.rogue)
        rankButton.label:ClearAllPoints()
        if T == STYLES.rogue then rankButton.label:SetPoint("LEFT", 16, 0)
        elseif T == STYLES.strike then rankButton.label:SetPoint("RIGHT", -2, 0)
        else rankButton.label:SetPoint("CENTER") end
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
    for i = 1, #SET_NAMES do Make.Set(i) end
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

    Pixel.BuildDrag() -- PIXEL 2
    Make.Options()
    Make.Ranks()
    Make.Minimap()
    -- COMPASS 6: Esc closes these two like any other window in the game.
    if UISpecialFrames then
        for _, name in ipairs({ "TrinketDeckOptions", "TrinketDeckRanks" }) do table.insert(UISpecialFrames, name) end
    end
    ApplyLayout()
    main:SetShown(db.shown)
    StartDriver() -- first, so windows can still open if drawing the panel ever fails
    ApplyStyle(db.style)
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
    if not sim then main.title:SetText(fight and "In combat" or "Trinkets") end
    main.title:SetTextColor(unpack(fight and T.colors.fight or T.calm))
    if wasFight ~= fight then
        if wasFight ~= nil then MOVES[db.style].fight(fight) end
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
                n.arriving = true -- PIXEL 5
                Tween(n, "arrive", .4, function(k)
                    if k == 1 then n.arriving = false end
                    n.scale = strike and 1 or Spring(k)
                    n.dx = strike and 70 * (1 - EaseOut(k)) or 0
                    Pose(n)
                end)
            end
        end
        if b.gripped ~= locked then
            local first = b.gripped == nil
            b.gripped = locked
            b.lock.art:SetTexture(ART .. (locked and "lockon" or "lockoff"))
            if locked and not first then MOVES[db.style].lock(b) end
        end
        b.lock.art:SetAlpha(locked and 1 or .72)
        b.lock.art:SetVertexColor(unpack(rogue and locked and GREEN or WHITE))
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
            Ease.FitKey(b) -- COMPASS 2
            if waiting ~= (b.waiting or false) then Light(b, waiting and T.spot.wait or nil) end
        end
    end
    local rows = math.max(1, math.ceil(count / COLS))
    bench:SetHeight(-T.bench.y + rows * T.bench.py + T.bench.tail)
    for i, slab in ipairs(main.slabs) do slab:SetShown(strike and i <= rows) end

    rankButton.label:SetText(strike and (char.ranked and "Ranked on" or "Ranked off") or "Ranked")
    rankButton.label:SetTextColor(unpack(char.ranked and (rogue and GREEN or strike and WHITE or TEAL) or GREY))
    rankButton:SetAlpha(char.ranked and 1 or .7)
    main.drop:SetVertexColor(unpack(char.ranked and GREEN or { .36, .38, .29 }))
    if not char.ranked or not db.motion then main.drop:SetAlpha(1) end
    RefreshRanks()

    for i, b in ipairs(setButtons) do
        local set = char.sets[i]
        b.label:SetText(SET_NAMES[i])
        b.key:SetText(KeyLabel(b:GetName()))
        Ease.FitPair(b) -- COMPASS 5
        -- The name makes room for its key, so the two stay centred together.
        if T.sets.align == "CENTER" then
            local wide = (b.key:GetText() or "") ~= "" and b.key:GetStringWidth() or 0
            b.label:ClearAllPoints()
            b.label:SetPoint("CENTER", wide and wide > 0 and -(wide + 4) / 2 or 0, 0)
        end
        local on = set ~= nil
        for _, slot in ipairs({ TOP, BOTTOM }) do
            if set and set[slot] and Worn(slot) ~= set[slot] then on = false end
        end
        Tone(b, on and "on" or "normal")
        b.label:SetAlpha(set and 1 or .55)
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
        if HasQueue() and (fight or HZ.Casting()) then -- HORIZON 3: or casting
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
end
end

---------------------------------------------------------------- events

local events = CreateFrame("Frame")
local on = {}

function on.PLAYER_LOGIN()
    TrinketDeckDB = TrinketDeckDB or {}
    TrinketDeckCharDB = TrinketDeckCharDB or {}
    db, char = TrinketDeckDB, TrinketDeckCharDB
    for key, value in pairs({ scale = 1, ground = 1, sound = true, motion = true, style = "rogue", locked = false, shown = true, angle = 3.6 }) do
        if db[key] == nil then db[key] = value end
    end
    if not STYLES[db.style] then db.style = "rogue" end
    db.pos = db.pos or { x = 0, y = -180 }
    char.order, char.sets, char.keys = char.order or {}, char.sets or {}, char.keys or {}
    char.rank = char.rank or {}
    char.keyItem = char.keyItem or {} -- COMPASS 2
    char.names = char.names or {} -- COMPASS 5
    C_Timer.After(3, function() Ease.AdoptKeys() end) -- COMPASS 2: once the bags have loaded
    for i, name in pairs(char.names or {}) do SET_NAMES[i] = name end -- COMPASS 5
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
    C_Timer.NewTicker(.5, function()
        RankStep()
        RefreshRanks()
    end)
    for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_STEALTH",
        "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_ENTERING_WORLD",
        "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_LOGOUT", "READY_CHECK" }) do -- HORIZON 5, 6
        events:RegisterEvent(event)
    end
end

function on.PLAYER_REGEN_DISABLED()
    -- Runs just before the game locks the panel, so tidy up now.
    StopMoving()
    EndPractice("A real fight. Practice stopped.")
    if binding then SetBinding(false) end
    Ease.EndRename(true) -- COMPASS 5: so typing never gets in the way of a fight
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
    -- HORIZON 4: Vanish got broken and the fight goes on, so the stealth pair no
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

-- HORIZON 5: a reload or a disconnect mid-fight used to forget what you had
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

-- HORIZON 6: a ready check is the last moment to fix your trinkets.
function on.READY_CHECK()
    EndPractice("Practice stopped for a ready check.")
    if InFight() or HasQueue() or RankPaused() then return end
    local text, button
    local set = not char.ranked and char.sets[2]
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = set and set[slot]
        if id and Worn(slot) ~= id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            text, button = "Ready check: your " .. SET_NAMES[2] .. " pair isn't on.", setButtons[2]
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
        Tween(button, "ready" .. i, .1, function() end, function() MOVES[db.style].ready(button, button.slot and button.h or T.sets.w * .8) end, i * .7)
    end
end

function on.PLAYER_EQUIPMENT_CHANGED(slot)
    HZ.NoticeOutside(slot) -- HORIZON 2
    Go()
end
on.BAG_UPDATE_DELAYED = Go
function on.PLAYER_ENTERING_WORLD()
    HZ.NoteWorn() -- HORIZON 2
    HZ.Restore() -- HORIZON 5
    Go()
end
on.PLAYER_ALIVE = Go
on.PLAYER_UNGHOST = Go
on.BAG_UPDATE_COOLDOWN = RefreshCooldowns

events:SetScript("OnEvent", function(_, event, ...) on[event](...) end)
events:RegisterEvent("PLAYER_LOGIN")

SLASH_TRINKETDECK1 = "/trinketdeck"
SlashCmdList.TRINKETDECK = function() SetPanelShown(not db.shown) end
