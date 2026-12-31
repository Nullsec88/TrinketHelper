-- Trinket Deck: a trinket manager for World of Warcraft: Forever.
-- Trinkets cannot be changed in combat. A pick made in combat waits, then goes
-- on as soon as combat drops (Vanish, Feign Death, or the end of the fight).

local TOP, BOTTOM = 13, 14
local SLOT_NAME = { [TOP] = "top", [BOTTOM] = "bottom" }
local MAX_SPOTS, COLS = 36, 6
local SET_NAMES = { "Opener", "Fight", "Escape" }
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLOW = "Interface\\Buttons\\UI-ActionButton-Border"
local EMPTY = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local GOLD, TEAL, GREY = { 1, .78, .25 }, { .3, .9, .8 }, { .62, .62, .68 }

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
local practiceUntil
local wasStealthed = false
local bags, order = {}, {}  -- bags[id] = {bag, slot, link, icon, bound}
local main, bench, options, ranks, rankButton, status, minimapButton, keyCatcher
local equipped, spots, setButtons = {}, {}, {}
local hovered, binding = nil, false
local layoutPending, keysPending, shownPending = false, false, false
local Refresh, Process, ApplyLayout, ApplyKeys, RefreshOptions, StartWorker, RankStep, RefreshRanks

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
    return InCombatLockdown() or UnitAffectingCombat("player") or practiceUntil ~= nil
end

local function Worn(slot) return GetInventoryItemID("player", slot) end
local function Other(slot) return slot == TOP and BOTTOM or TOP end

local function ItemName(id)
    return id and (C_Item.GetItemNameByID(id) or ("item " .. id)) or "nothing"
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
    for bag = 0, 4 do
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
end

-- Spare trinkets can all live in one bag. Moves one item per step.
local function GatherStep()
    if not char.bag then return false end
    if GetCursorInfo() then return true end
    gatherSteps = gatherSteps + 1
    if gatherSteps > 40 then return false end
    for _, home in pairs(bags) do
        if home.bag ~= char.bag then
            if home.locked then return true end
            local free, family = C_Container.GetContainerNumFreeSlots(char.bag)
            local list = C_Container.GetContainerFreeSlots(char.bag)
            if not free or free == 0 or (family and family ~= 0) or not list or #list == 0 then
                Say("Your trinket bag is full, so I left the rest.", GOLD)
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
    if equipped[slot] then equipped[slot].flash:Stop(); equipped[slot].flash:Play() end
    if char.bag then gathering, gatherSteps = true, 0 end
end

Process = function()
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and Worn(slot) == queue[slot] then FinishSlot(slot) end
    end
    if not HasQueue() or InFight() or UnitIsDeadOrGhost("player") then return end

    for _, slot in ipairs({ TOP, BOTTOM }) do
        if queue[slot] and not Owned(queue[slot]) then
            Say(ItemName(queue[slot]) .. " isn't in your bags.", GOLD)
            ClearSlot(slot)
        end
    end

    -- Trading places between the two worn slots comes first and goes alone.
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = queue[slot]
        if id and not bags[id] then
            if GetCursorInfo() or IsInventoryItemLocked(TOP) or IsInventoryItemLocked(BOTTOM) then return end
            tries = tries + 1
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
    if Worn(TOP) == id then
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

local function KeepTime(id) return char.keep[id] or EffectTime(id) end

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
    return practiceUntil and "Lined up. Goes on when practice ends." or "Lined up. Goes on when combat drops."
end

local function Pick(id, slot)
    if not id then return end
    local stuck = Locked(slot) and slot or LockedSlot(id) == Other(slot) and Other(slot)
    if stuck then
        Say("The " .. SLOT_NAME[stuck] .. " slot is locked. Click its padlock to unlock.", GOLD)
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
    Hold(slot, id)
    Click(true)
    if InFight() then Say(WaitingText(), GOLD) end
    Go()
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
    ClearQueue()
    tries = 0
    Scan()
    local missing
    for _, slot in ipairs({ TOP, BOTTOM }) do
        local id = set[slot]
        if id and not Owned(id) then
            missing = id
        elseif id and not Locked(slot) and LockedSlot(id) ~= Other(slot) then
            if Worn(slot) ~= id then queue[slot], auto[slot] = id, byRule end
            if not byRule then Hold(slot, id) end
        end
    end
    if not byRule then Click(true) end
    if missing then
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

local function StartPractice()
    if InFight() then return Say("Already in a fight.") end
    practiceUntil = GetTime() + 8
    Say("Practice fight: pick a trinket now.", GOLD)
    C_Timer.After(8, function()
        practiceUntil = nil
        Say("Practice over.")
        if not InFight() then LeftCombat() end
        Refresh()
    end)
    Refresh()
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

---------------------------------------------------------------- drawing

local function Fill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE)
    t:SetVertexColor(r, g, b, a)
    return t
end

local function Panel(frame)
    local edge = Fill(frame, "BACKGROUND", .32, .26, .14, .95)
    edge:SetAllPoints()
    local body = frame:CreateTexture(nil, "BORDER")
    body:SetTexture(WHITE)
    body:SetPoint("TOPLEFT", 1, -1)
    body:SetPoint("BOTTOMRIGHT", -1, 1)
    body:SetGradient("VERTICAL", CreateColor(.04, .04, .06, .95), CreateColor(.10, .10, .14, .95))
end

local function Text(parent, size, flags)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(STANDARD_TEXT_FONT, size, flags or "")
    f:SetShadowOffset(1, -1)
    return f
end

local function KeyLabel(name)
    for key, target in pairs(char.keys) do
        if target == name then
            return (key:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a"):gsub("BUTTON", "M"):gsub("NUMPAD", "N"))
        end
    end
    return ""
end

local function DressIcon(b, size)
    b:SetSize(size, size)
    b.edge = Fill(b, "BACKGROUND", 0, 0, 0, 1)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(.07, .93, .07, .93)
    local shine = b:CreateTexture(nil, "HIGHLIGHT")
    shine:SetTexture(WHITE)
    shine:SetVertexColor(1, 1, 1, .16)
    shine:SetAllPoints(b.icon)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    b.cooldown:EnableMouse(false)
    -- Labels sit above the cooldown sweep.
    b.over = CreateFrame("Frame", nil, b)
    b.over:SetAllPoints()
    b.over:SetFrameLevel(b.cooldown:GetFrameLevel() + 2)
    b.over:EnableMouse(false)
    b.key = Text(b.over, 10, "OUTLINE")
    b.key:SetPoint("TOPRIGHT", -2, -2)
    b.rank = Text(b.over, 11, "OUTLINE")
    b.rank:SetPoint("TOPLEFT", 2, -2)
    b.rank:SetTextColor(unpack(GOLD))
    b.tag = Text(b.over, 9, "OUTLINE")
    b.tag:SetPoint("BOTTOM", 0, 2)
    b.glow = b.over:CreateTexture(nil, "OVERLAY")
    b.glow:SetTexture(GLOW)
    b.glow:SetBlendMode("ADD")
    b.glow:SetPoint("CENTER")
    b.glow:SetSize(size * 1.8, size * 1.8)
    b.glow:SetAlpha(0)
    b.pulse = b.glow:CreateAnimationGroup()
    b.pulse:SetLooping("BOUNCE")
    local p = b.pulse:CreateAnimation("Alpha")
    p:SetFromAlpha(.25); p:SetToAlpha(1); p:SetDuration(.45)
    b.white = b.over:CreateTexture(nil, "OVERLAY")
    b.white:SetTexture(WHITE)
    b.white:SetAllPoints(b.icon)
    b.white:SetAlpha(0)
    b.flash = b.white:CreateAnimationGroup()
    local f = b.flash:CreateAnimation("Alpha")
    f:SetFromAlpha(.9); f:SetToAlpha(0); f:SetDuration(.5); f:SetSmoothing("OUT")
end

local function Pulse(b, on, color)
    if on then
        b.glow:SetVertexColor(color[1], color[2], color[3])
        if not b.pulse:IsPlaying() then b.pulse:Play() end
    elseif b.pulse:IsPlaying() then
        b.pulse:Stop()
        b.glow:SetAlpha(0)
    end
end

local function SetCooldown(b, start, duration)
    -- The game may hide timings from add-ons in some fights; never touch those.
    if issecretvalue and (issecretvalue(start) or issecretvalue(duration)) then return end
    if start and duration and duration > 1.5 then
        b.cooldown:SetCooldown(start, duration)
    else
        b.cooldown:Clear()
    end
end

local function Help(b, build)
    b:HookScript("OnEnter", function(self)
        hovered = self
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if binding then
            GameTooltip:SetText("Press a key for this button")
            GameTooltip:AddLine("Right-click clears it. Esc finishes.", .3, .9, .8, true)
        else
            build(self, GameTooltip)
        end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function(self)
        if hovered == self then hovered = nil end
        GameTooltip:Hide()
    end)
end

local function Hint(tip, text) tip:AddLine(text, .3, .9, .8, true) end

---------------------------------------------------------------- keys

local function BindKey(target, key)
    for old, name in pairs(char.keys) do
        if name == target:GetName() then char.keys[old] = nil end
    end
    if key then
        local replaced = GetBindingAction(key)
        char.keys[key] = target:GetName()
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
        if _G[name] then SetOverrideBindingClick(main, false, key, name, "LeftButton") end
    end
end

local function WithModifiers(key)
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return key
end

local function SetBinding(on)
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

local function BuildEquipped(slot, x)
    local b = CreateFrame("Button", slot == TOP and "TrinketDeckTop" or "TrinketDeckBottom", main,
        "SecureActionButtonTemplate")
    DressIcon(b, 50)
    b:SetPoint("TOPLEFT", x, -24)
    b.slot = slot
    b.empty = EMPTY
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "/use " .. slot)
    b.next = b.over:CreateTexture(nil, "OVERLAY", nil, 2)
    b.next:SetSize(24, 24)
    b.next:SetPoint("BOTTOMRIGHT", 5, -5)
    b.next:SetTexCoord(.07, .93, .07, .93)
    b:HookScript("PostClick", function(self, button, down)
        if down or BindingClick(self, button) then return end
        if button ~= "RightButton" then return end
        if queue[slot] and not auto[slot] then
            ClearSlot(slot)
            hold[slot] = nil
            Say("Swap cancelled.")
            Click(false)
        elseif hold[slot] then
            hold[slot] = nil
            Say("Ranked swap is choosing this slot again.", TEAL)
            Click(true)
        elseif auto[slot] and not char.ranked then
            ClearSlot(slot)
            Say("Swap cancelled.")
            Click(false)
        end
        RankStep()
        Refresh()
    end)
    Help(b, function(_, tip)
        if not tip:SetInventoryItem("player", slot) then
            tip:SetText("Empty " .. SLOT_NAME[slot] .. " trinket slot")
        end
        tip:AddLine(" ")
        Hint(tip, "Left-click: use this trinket")
        if queue[slot] then
            Hint(tip, "Next up: " .. ItemName(queue[slot]))
            if not auto[slot] or not char.ranked then Hint(tip, "Right-click: cancel that swap") end
        elseif hold[slot] then
            Hint(tip, "Held: you picked this by hand, so ranked swap leaves it on until you use it")
            Hint(tip, "Right-click: let ranked swap choose again")
        end
    end)
    b.rank:ClearAllPoints()
    b.rank:SetPoint("LEFT", 3, 0)

    -- The padlock is an ordinary button on top, so it works in combat too.
    local lock = CreateFrame("Button", nil, b)
    b.lock = lock
    lock:SetSize(18, 18)
    lock:SetPoint("TOPLEFT", -3, 3)
    lock:SetFrameLevel(b.over:GetFrameLevel() + 2)
    lock.back = Fill(lock, "BACKGROUND", .05, .05, .07, .9)
    lock.back:SetAllPoints()
    -- Drawn from plain shapes: a body, and a shackle that lifts when open.
    lock.body = Fill(lock, "ARTWORK", 1, 1, 1, 1)
    lock.body:SetSize(10, 7)
    lock.body:SetPoint("BOTTOM", 0, 3)
    lock.bar = Fill(lock, "ARTWORK", 1, 1, 1, 1)
    lock.bar:SetSize(8, 2)
    lock.bar:SetPoint("BOTTOM", lock.body, "TOP", 0, 3)
    lock.left = Fill(lock, "ARTWORK", 1, 1, 1, 1)
    lock.left:SetSize(2, 4)
    lock.left:SetPoint("BOTTOMLEFT", lock.body, "TOPLEFT", 1, 0)
    lock.right = Fill(lock, "ARTWORK", 1, 1, 1, 1)
    lock.right:SetSize(2, 4)
    lock.right:SetPoint("BOTTOMRIGHT", lock.body, "TOPRIGHT", -1, 0)
    lock:RegisterForClicks("AnyUp")
    lock:SetScript("OnClick", function() ToggleLock(slot) end)
    lock:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Locked(slot) and "Locked" or "Unlocked")
        Hint(GameTooltip, Locked(slot) and "Click: unlock, so this trinket can be swapped again"
            or "Click: keep this trinket in this slot, no matter the ranking or pair")
        GameTooltip:Show()
    end)
    lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
    equipped[slot] = b
end

local function SpotUnderMouse()
    for _, b in ipairs(spots) do
        if b:IsShown() and b:IsMouseOver() then return b end
    end
end

local function BuildSpot(index)
    local b = CreateFrame("Button", "TrinketDeckSpot" .. index, bench)
    DressIcon(b, 34)
    b:SetPoint("TOPLEFT", 8 + ((index - 1) % COLS) * 37, -6 - math.floor((index - 1) / COLS) * 37)
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if button == "LeftButton" then Pick(self.id, TOP)
        elseif button == "RightButton" then Pick(self.id, BOTTOM) end
    end)
    b:SetScript("OnDragStart", function(self) self:SetAlpha(.4) end)
    b:SetScript("OnDragStop", function(self)
        self:SetAlpha(1)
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
        local home = bags[self.id]
        if home then
            tip:SetBagItem(home.bag, home.slot)
        else
            tip:SetInventoryItem("player", Worn(TOP) == self.id and TOP or BOTTOM)
        end
        tip:AddLine(" ")
        Hint(tip, "Left-click: goes in the TOP slot, replacing " .. ItemName(Worn(TOP)))
        Hint(tip, "Right-click: goes in the BOTTOM slot, replacing " .. ItemName(Worn(BOTTOM)))
        Hint(tip, "Drag onto another trinket to trade places")
        if InFight() then tip:AddLine("You're in combat, so it waits until combat drops.", 1, .78, .25, true) end
    end)
    b:Hide()
    spots[index] = b
end

local function SmallButton(parent, name, width, height)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(width, height)
    b.back = Fill(b, "BACKGROUND", .2, .19, .24, 1)
    b.back:SetAllPoints()
    local hi = b:CreateTexture(nil, "HIGHLIGHT")
    hi:SetTexture(WHITE)
    hi:SetVertexColor(1, .78, .25, .22)
    hi:SetAllPoints()
    b.label = Text(b, 11)
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetTextColor(.95, .93, .88)
    b:RegisterForClicks("AnyUp")
    return b
end

local function BuildSet(index)
    local b = SmallButton(main, "TrinketDeckSet" .. index, 106, 16)
    b:SetPoint("TOPLEFT", 122, -24 - (index - 1) * 17)
    b.minis = {}
    for i = 1, 2 do
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetSize(14, 14)
        t:SetPoint("RIGHT", -1 - (2 - i) * 15, 0)
        t:SetTexCoord(.07, .93, .07, .93)
        b.minis[i] = t
    end
    b.key = Text(b, 9, "OUTLINE")
    b.key:SetPoint("RIGHT", -34, 0)
    b:SetScript("OnClick", function(self, button)
        if BindingClick(self, button) then return end
        if button == "LeftButton" then
            WearSet(index)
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
            tip:AddLine("Top: " .. ItemName(set[TOP]), 1, 1, 1)
            tip:AddLine("Bottom: " .. ItemName(set[BOTTOM]), 1, 1, 1)
            Hint(tip, "Left-click: put both on (waits if you're in combat)")
            Hint(tip, "Shift + right-click: save what you're wearing over it")
        else
            Hint(tip, "Right-click: save the two trinkets you're wearing now")
        end
    end)
    setButtons[index] = b
end

local function SetName(index) return index and SET_NAMES[index] or "Off" end
local function NextSet(index)
    index = (index or 0) + 1
    return SET_NAMES[index] and index or nil
end

local function BuildOptions()
    options = CreateFrame("Frame", "TrinketDeckOptions", UIParent)
    options:SetSize(236, 250)
    options:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    options:SetFrameStrata("DIALOG")
    options:SetClampedToScreen(true)
    options:EnableMouse(true)
    Panel(options)
    options:Hide()
    local title = Text(options, 12)
    title:SetPoint("TOPLEFT", 10, -9)
    title:SetText("Trinket Deck settings")
    title:SetTextColor(unpack(GOLD))
    options.rows = {}
    local y = -30
    local function Row(label, help, onClick)
        local b = SmallButton(options, nil, 216, 20)
        b:SetPoint("TOPLEFT", 10, y)
        y = y - 23
        b.getLabel = label
        b:SetScript("OnClick", function() onClick(); Click(true); RefreshOptions(); Refresh() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label())
            GameTooltip:AddLine(help, .3, .9, .8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(options.rows, b)
    end
    Row(function() return "When I stealth, wear: " .. SetName(char.stealthSet) end,
        "Puts this pair on every time you go into stealth. After a Vanish it goes on once combat drops. A trinket you picked yourself always wins. Ranked swap pauses until you leave stealth.",
        function() char.stealthSet = NextSet(char.stealthSet) end)
    Row(function() return "After combat, wear: " .. SetName(char.afterSet) end,
        "Puts this pair back on when a fight ends, so you're ready for the next one. Not used while Ranked is on.",
        function() char.afterSet = NextSet(char.afterSet) end)
    Row(function()
        return "Keep spares in: " .. (not char.bag and "Any bag" or char.bag == 0 and "Backpack" or "Bag " .. char.bag)
    end, "Moves your spare trinkets into one bag, and returns them there after each swap. Bag 1 is the one next to your backpack.",
        function()
            repeat
                char.bag = (char.bag or -1) + 1
                if char.bag > 4 then char.bag = nil end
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
    Row(function() return binding and "Finish setting keys" or "Set keys" end,
        "Click this, point at any trinket or pair, and press the key you want. Keys on spare trinkets put them in the top slot.",
        function() SetBinding(not binding) end)
    Row(function() return "Practice fight (8 seconds)" end,
        "Acts as if you're in combat for 8 seconds, so you can try lining up swaps somewhere safe.",
        StartPractice)
    Row(function() return "Size: " .. math.floor(db.scale * 100 + .5) .. "%" end,
        "Makes the whole panel bigger. Goes back to small after 150%.",
        function() db.scale = db.scale >= 1.45 and .8 or db.scale + .1; ApplyLayout() end)
    Row(function() return "Panel: " .. (db.locked and "Locked" or "Can be moved") end,
        "Lock the panel so it can't be dragged by accident. To move it, drag the title bar.",
        function() db.locked = not db.locked end)
    Row(function() return "Sounds: " .. (db.sound and "On" or "Off") end,
        "Small click sounds when you line up or cancel a swap.",
        function() db.sound = not db.sound end)
    Row(function() return "Close" end, "Close these settings.",
        function()
            if binding then SetBinding(false) end
            options:Hide()
        end)
end

RefreshOptions = function()
    if not options then return end
    for _, b in ipairs(options.rows) do b.label:SetText(b.getLabel()) end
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

---------------------------------------------------------------- ranked window

local SLOT_CHOICES = { both = TOP, [TOP] = BOTTOM, [BOTTOM] = "both" }
local SLOT_LABEL = { both = "Both slots", [TOP] = "Top slot only", [BOTTOM] = "Bottom slot only" }

local function TimeText(seconds)
    if seconds >= 60 then return string.format("%d:%02d", seconds / 60, seconds % 60) end
    return math.ceil(seconds) .. "s"
end

local function RowHelp(b, title, text)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(type(title) == "function" and title() or title)
        GameTooltip:AddLine(text, .3, .9, .8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function BuildRankRow(i)
    local row = SmallButton(ranks, nil, 400, 24)
    row:SetPoint("TOPLEFT", 10, -60 - (i - 1) * 26)
    row.index = i
    row.number = Text(row, 12, "OUTLINE")
    row.number:SetPoint("LEFT", 5, 0)
    row.number:SetText(i)
    row.number:SetTextColor(unpack(GOLD))
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 22, 0)
    row.icon:SetTexCoord(.07, .93, .07, .93)
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", 47, 0)
    row.label:SetWidth(130)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.state = Text(row, 10)
    row.state:SetPoint("RIGHT", -184, 0)
    local function Small(text, width, right, onClick)
        local b = SmallButton(row, nil, width, 18)
        b:SetPoint("RIGHT", right, 0)
        b.back:SetVertexColor(.3, .28, .34)
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER")
        b.label:SetText(text)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick", function(_, button) onClick(button); RanksChanged() end)
        return b
    end
    row.up = Small("Up", 24, -58, function() MoveRank(i, i - 1) end)
    row.down = Small("Dn", 24, -32, function() MoveRank(i, i + 1) end)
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
        "Drag it onto another row to move it, or use Up and Dn.")
    row:RegisterForDrag("LeftButton")
    row:SetScript("OnDragStart", function(self) self:SetAlpha(.4) end)
    row:SetScript("OnDragStop", function(self)
        self:SetAlpha(1)
        for _, other in ipairs(ranks.rows) do
            if other ~= self and other:IsShown() and other:IsMouseOver() then
                MoveRank(i, other.index)
                return RanksChanged()
            end
        end
    end)
    ranks.rows[i] = row
end

local function BuildRankAdd(i)
    local b = CreateFrame("Button", nil, ranks)
    DressIcon(b, 28)
    b:RegisterForClicks("AnyUp")
    b:SetScript("OnClick", function(self)
        if not self.id then return end
        AddRank(self.id)
        RanksChanged()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local home = bags[self.id]
        if home then
            GameTooltip:SetBagItem(home.bag, home.slot)
        else
            GameTooltip:SetInventoryItem("player", Worn(TOP) == self.id and TOP or BOTTOM)
        end
        GameTooltip:AddLine(" ")
        Hint(GameTooltip, "Click: add to the bottom of the ranked list")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ranks.adds[i] = b
end

local function BuildRanks()
    ranks = CreateFrame("Frame", "TrinketDeckRanks", UIParent)
    ranks:SetSize(420, 200)
    ranks:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
    ranks:SetFrameStrata("DIALOG")
    ranks:SetClampedToScreen(true)
    ranks:EnableMouse(true)
    Panel(ranks)
    ranks:Hide()
    ranks.rows, ranks.adds, ranks.buttons = {}, {}, {}
    local title = Text(ranks, 12)
    title:SetPoint("TOPLEFT", 10, -9)
    title:SetText("Ranked Trinket Swap")
    title:SetTextColor(unpack(GOLD))
    local sub = Text(ranks, 10)
    sub:SetPoint("TOPLEFT", 10, -27)
    sub:SetText("Wears the highest trinkets that are ready. Swaps wait until you're out of combat.")
    sub:SetTextColor(unpack(GREY))
    for i = 1, MAX_RANKS do BuildRankRow(i) end
    ranks.keepTitle = Text(ranks, 10)
    ranks.keepTitle:SetPoint("BOTTOM", ranks.rows[1].keep, "TOP", 0, 6)
    ranks.keepTitle:SetText("Keep on")
    ranks.keepTitle:SetTextColor(unpack(GREY))
    ranks.addTitle = Text(ranks, 10)
    ranks.addTitle:SetTextColor(unpack(GREY))
    for i = 1, MAX_SPOTS do BuildRankAdd(i) end
    local function Button(label, help, onClick)
        local b = SmallButton(ranks, nil, 400, 20)
        b.getLabel = label
        b:SetScript("OnClick", function() onClick(); Click(true); RefreshRanks() end)
        RowHelp(b, label, help)
        table.insert(ranks.buttons, b)
    end
    Button(function() return "Ranked swap: " .. (char.ranked and "On" or "Off") end,
        "When you use a trinket, the next ready one goes on. The better one comes back when it's ready again. If they're all down, your highest ranked go on. Swaps wait for combat to drop.",
        function() SetRanked(not char.ranked) end)
    Button(function() return "Swaps in: " .. SLOT_LABEL[char.rankSlots] end,
        "Choose which slots ranked swap may change. To keep one trinket on for good, use its Lock button above.",
        function() char.rankSlots = SLOT_CHOICES[char.rankSlots]; wipe(hold); RankStep(); Go() end)
    Button(function() return "Close" end, "Close this window.", function() ranks:Hide() end)
end

RefreshRanks = function()
    if not ranks or not ranks:IsShown() then return end
    for i, row in ipairs(ranks.rows) do
        local id = char.rank[i]
        row:SetShown(id ~= nil)
        if id then
            row.icon:SetTexture(ItemIcon(id))
            row.label:SetText(ItemName(id))
            row.up:SetAlpha(i > 1 and 1 or .3)
            row.down:SetAlpha(i < #char.rank and 1 or .3)
            local slot = LockedSlot(id)
            row.lock.label:SetText(slot == TOP and "Top" or slot == BOTTOM and "Bottom" or "Lock")
            row.lock.label:SetTextColor(unpack(slot and TEAL or { .95, .93, .88 }))
            if slot then row.lock.back:SetVertexColor(.12, .36, .33) else row.lock.back:SetVertexColor(.3, .28, .34) end
            row.keep.label:SetText(KeepTime(id) .. " sec")
            row.keep.label:SetTextColor(unpack(char.keep[id] and GOLD or { .95, .93, .88 }))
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
    local y = -60 - #char.rank * 26 - 4
    ranks.addTitle:ClearAllPoints()
    ranks.addTitle:SetPoint("TOPLEFT", 10, y)
    ranks.addTitle:SetText(#char.rank == 0 and "Click your best trinket first, then the next best:" or "Click to add:")
    y = y - 16
    local n = 0
    for _, id in ipairs(order) do
        if not RankOf(id) and n < MAX_SPOTS then
            n = n + 1
            local b = ranks.adds[n]
            b.id = id
            b.icon:SetTexture(ItemIcon(id))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", 10 + ((n - 1) % 12) * 33, y - math.floor((n - 1) / 12) * 32)
            b:Show()
        end
    end
    for i = n + 1, MAX_SPOTS do ranks.adds[i].id = nil; ranks.adds[i]:Hide() end
    y = y - math.ceil(n / 12) * 32 - 6
    for _, b in ipairs(ranks.buttons) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 10, y)
        b.label:SetText(b.getLabel())
        y = y - 23
    end
    ranks:SetHeight(-y + 6)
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

local function SetPanelShown(on)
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

local function BuildMinimap()
    local b = CreateFrame("Button", "TrinketDeckMinimapButton", Minimap)
    minimapButton = b
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    local icon = b:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexCoord(.08, .92, .08, .92)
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

local function Build()
    main = CreateFrame("Frame", "TrinketDeckFrame", UIParent)
    main:SetSize(236, 80)
    main:SetMovable(true)
    main:SetClampedToScreen(true)
    main:EnableMouse(true)
    Panel(main)

    local bar = CreateFrame("Frame", nil, main)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT", -148, 0)
    bar:SetHeight(20)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function()
        if db.locked then return Say("The panel is locked. Unlock it in settings.") end
        if InCombatLockdown() then return Say("The panel can't move in combat.") end
        main.moving = true
        main:StartMoving()
    end)
    bar:SetScript("OnDragStop", StopMoving)
    main.title = Text(bar, 11)
    main.title:SetPoint("LEFT", 9, 0)

    local gear = SmallButton(main, nil, 58, 16)
    gear:SetPoint("TOPRIGHT", -8, -4)
    gear.label:SetText("Settings")
    gear:SetScript("OnClick", ToggleOptions)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Settings")
        Hint(GameTooltip, "Stealth swaps, keys, trinket bag, practice, size")
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

    rankButton = SmallButton(main, "TrinketDeckRanked", 74, 16)
    rankButton:SetPoint("TOPRIGHT", -70, -4)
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

    BuildEquipped(TOP, 8)
    BuildEquipped(BOTTOM, 64)
    for i = 1, #SET_NAMES do BuildSet(i) end

    bench = CreateFrame("Frame", nil, main)
    bench:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 0, 1)
    bench:SetSize(236, 60)
    bench:EnableMouse(true)
    Panel(bench)
    for i = 1, MAX_SPOTS do BuildSpot(i) end
    status = Text(bench, 10)
    status:SetPoint("BOTTOMLEFT", 8, 6)
    status:SetPoint("BOTTOMRIGHT", -8, 6)
    status:SetJustifyH("LEFT")
    status:SetWordWrap(false)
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

    BuildOptions()
    BuildRanks()
    BuildMinimap()
    ApplyLayout()
    main:SetShown(db.shown)

    local elapsed = 0
    main:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < .2 then return end
        elapsed = 0
        if practiceUntil then
            main.title:SetText("PRACTICE " .. math.max(0, math.ceil(practiceUntil - GetTime())))
        end
        if status.untilTime > 0 and GetTime() > status.untilTime then
            status.untilTime = 0
            Refresh()
        end
    end)
end

---------------------------------------------------------------- refresh

local function RefreshCooldowns()
    for slot, b in pairs(equipped) do
        SetCooldown(b, GetInventoryItemCooldown("player", slot))
    end
    for _, b in ipairs(spots) do
        if b.id then
            local home = bags[b.id]
            if home then
                SetCooldown(b, C_Container.GetContainerItemCooldown(home.bag, home.slot))
            else
                SetCooldown(b, GetInventoryItemCooldown("player", Worn(TOP) == b.id and TOP or BOTTOM))
            end
        end
    end
end

Refresh = function()
    if not main then return end
    local fight = InFight()
    if not practiceUntil then main.title:SetText(fight and "IN COMBAT" or "TRINKETS") end
    if fight then main.title:SetTextColor(1, .4, .32) else main.title:SetTextColor(unpack(GOLD)) end

    for slot, b in pairs(equipped) do
        local id = Worn(slot)
        b.icon:SetTexture(ItemIcon(id))
        b.key:SetText(KeyLabel(b:GetName()))
        local held = char.ranked and hold[slot] and Managed(slot) and hold[slot].id == id
        local locked = Locked(slot)
        b.tag:SetText(locked and locked == id and "LOCKED" or held and "HELD" or slot == TOP and "TOP" or "BOTTOM")
        b.tag:SetTextColor(unpack((locked or held) and TEAL or { 1, 1, 1 }))
        b.rank:SetText(char.ranked and id and RankOf(id) or "")
        local waiting = queue[slot]
        b.next:SetShown(waiting ~= nil)
        if waiting then b.next:SetTexture(ItemIcon(waiting)) end
        b.edge:SetVertexColor(unpack(waiting and GOLD or locked and TEAL or { .45, .42, .36 }))
        for _, part in ipairs({ "body", "bar", "left", "right" }) do
            b.lock[part]:SetVertexColor(unpack(locked and TEAL or { .55, .55, .6 }))
        end
        b.lock.right:SetShown(locked and true or false)
        Pulse(b, waiting ~= nil, GOLD)
    end

    local count = math.min(#order, MAX_SPOTS)
    for i, b in ipairs(spots) do
        local id = i <= count and order[i] or nil
        b.id = id
        b:SetShown(id ~= nil)
        if id then
            local worn = Worn(TOP) == id and TOP or Worn(BOTTOM) == id and BOTTOM
            local waiting = queue[TOP] == id and TOP or queue[BOTTOM] == id and BOTTOM
            b.icon:SetTexture(ItemIcon(id))
            b.icon:SetDesaturated(worn and not bags[id] or false)
            b.icon:SetAlpha(worn and not bags[id] and .45 or 1)
            b.key:SetText(KeyLabel(b:GetName()))
            b.rank:SetText(char.ranked and RankOf(id) or "")
            local mark = waiting or worn
            b.tag:SetText(mark == TOP and "TOP" or mark == BOTTOM and "BOT" or "")
            b.tag:SetTextColor(unpack(waiting and GOLD or GREY))
            b.edge:SetVertexColor(unpack(waiting and GOLD or { .25, .25, .3 }))
            Pulse(b, waiting and true or false, GOLD)
        else
            Pulse(b, false)
        end
    end
    bench:SetHeight(math.max(1, math.ceil(count / COLS)) * 37 + 28)

    rankButton.label:SetText(char.ranked and "Ranked: On" or "Ranked: Off")
    if char.ranked then rankButton.back:SetVertexColor(.12, .36, .33) else rankButton.back:SetVertexColor(.2, .19, .24) end
    RefreshRanks()

    for i, b in ipairs(setButtons) do
        local set = char.sets[i]
        b.label:SetText(SET_NAMES[i])
        b.label:SetAlpha(set and 1 or .5)
        b.key:SetText(KeyLabel(b:GetName()))
        local on = set ~= nil
        for n, slot in ipairs({ TOP, BOTTOM }) do
            b.minis[n]:SetShown(set ~= nil and set[slot] ~= nil)
            if set and set[slot] then b.minis[n]:SetTexture(ItemIcon(set[slot])) end
            if set and set[slot] and Worn(slot) ~= set[slot] then on = false end
        end
        if on then b.back:SetVertexColor(.12, .36, .33) else b.back:SetVertexColor(.2, .19, .24) end
    end

    if status.untilTime == 0 then
        if HasQueue() and fight then
            status:SetText(WaitingText())
            status:SetTextColor(unpack(GOLD))
        else
            local spare = next(bags) ~= nil
            status:SetText(spare and "Left-click: top slot.  Right-click: bottom." or "No spare trinkets in your bags.")
            status:SetTextColor(unpack(GREY))
        end
    end
    RefreshCooldowns()
end

---------------------------------------------------------------- events

local events = CreateFrame("Frame")
local on = {}

function on.PLAYER_LOGIN()
    TrinketDeckDB = TrinketDeckDB or {}
    TrinketDeckCharDB = TrinketDeckCharDB or {}
    db, char = TrinketDeckDB, TrinketDeckCharDB
    for key, value in pairs({ scale = 1, sound = true, locked = false, shown = true, angle = 3.6 }) do
        if db[key] == nil then db[key] = value end
    end
    db.pos = db.pos or { x = 0, y = -180 }
    char.order, char.sets, char.keys = char.order or {}, char.sets or {}, char.keys or {}
    char.rank = char.rank or {}
    char.lock = char.lock or {}
    char.rankSlots = char.rankSlots or "both"
    char.keep = char.keep or {}
    char.rankWait = nil -- one wait for everything, replaced by a time per trinket
    for _, slot in ipairs({ TOP, BOTTOM }) do
        if char.lock[slot] == true then char.lock[slot] = Worn(slot) end -- older locks
    end
    Build()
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
        "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        events:RegisterEvent(event)
    end
end

function on.PLAYER_REGEN_DISABLED()
    -- Runs just before the game locks the panel, so tidy up now.
    StopMoving()
    if binding then SetBinding(false) end
    Refresh()
end

function on.PLAYER_REGEN_ENABLED()
    if layoutPending then ApplyLayout() end
    if keysPending then ApplyKeys() end
    if shownPending then SetPanelShown(db.shown) end
    LeftCombat()
    -- The game can report combat for a beat longer, so keep checking briefly.
    if HasQueue() then C_Timer.After(.1, Go); C_Timer.After(.5, Go) end
end

function on.UPDATE_STEALTH()
    local now = IsStealthed()
    if now and not wasStealthed and char.stealthSet then WearSet(char.stealthSet, true) end
    wasStealthed = now
end

on.PLAYER_EQUIPMENT_CHANGED = Go
on.BAG_UPDATE_DELAYED = Go
on.PLAYER_ENTERING_WORLD = Go
on.PLAYER_ALIVE = Go
on.PLAYER_UNGHOST = Go
on.BAG_UPDATE_COOLDOWN = RefreshCooldowns

events:SetScript("OnEvent", function(_, event) on[event]() end)
events:RegisterEvent("PLAYER_LOGIN")

SLASH_TRINKETDECK1 = "/trinketdeck"
SlashCmdList.TRINKETDECK = function() SetPanelShown(not db.shown) end
