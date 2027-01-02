-- Reads what a trinket does from its text and estimates its damage where you are.
-- Everything here is an estimate: the game doesn't say how often a "chance on hit" happens.
local D = {}
TrinketHelperDamage = D
local P = TrinketHelperPlaces

local BITS = { { "Holy", 2 }, { "Fire", 4 }, { "Nature", 8 }, { "Frost", 16 }, { "Shadow", 32 }, { "Arcane", 64 } }
local KINDS = { humanoid = "Humanoid", beast = "Beast", demon = "Demon", undead = "Undead", elemental = "Elemental", giant = "Giant",
    dragonkin = "Dragonkin", mechanical = "Mechanical", naga = "Naga", satyr = "Satyr", murloc = "Murloc", troll = "Troll", orc = "Orc", ogre = "Ogre",
    gnome = "Gnome", dwarf = "Dwarf", dwarves = "Dwarf", elf = "Elf", elves = "Elf", worgen = "Worgen", furbolg = "Furbolg", dinosaur = "Dinosaur",
    plant = "Plant", aquatic = "Aquatic" }
local TIMES = { twice = 2, double = 2, doubled = 2, triple = 3, tripled = 3, quadruple = 4, quadrupled = 4 }
local PROCS = 2      -- how often a minute "a chance" is taken to happen when no percent is given
local SWINGS = 30    -- hits or casts a minute, for the ones that give a percent
D.SIXTY = 18000      -- damage a minute of a level 60 without trinkets, for what 1% crit or hit is worth

local function Has(mask, b) return math.floor((mask or 0) / b) % 2 == 1 end

local function Plain(v) if issecretvalue and issecretvalue(v) then return nil end return v end
D.Plain = Plain

-- Every enemy type named in a piece of text.
local function KindsIn(text)
    local found, seen = {}, {}
    for word in text:gmatch("%a+") do
        local kind = KINDS[word] or KINDS[word:gsub("s$", "")]
        if kind and not seen[kind] then seen[kind] = true; table.insert(found, kind) end
    end
    return #found > 0 and found or nil
end

local function SchoolIn(words)
    local mask = 0
    for _, s in ipairs(BITS) do if words:find(s[1]:lower(), 1, true) then mask = mask + s[2] end end
    return mask > 0 and mask or nil
end

local function Seconds(text, pattern)
    local n, unit = text:match(pattern .. " ([%d%.]+) (%a+)")
    n = tonumber(n)
    return n and (unit:find("^min") and n * 60 or unit:find("^sec") and n) or nil
end

-- lines: the tooltip's words. Gives a list of { per = damage a minute, school, vs, times, only, role }.
function D.Read(lines)
    local all = {}
    for _, raw in ipairs(lines) do
        raw = Plain(raw)
        if type(raw) ~= "string" then return nil end -- hidden right now
        local line = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("%s+", " "):lower()
        local use = line:find("^ ?use:") ~= nil
        local effect = use or line:find("^ ?equip:") or line:find("^ ?chance on hit:") or line:find("^ ?%+%d+")
        if effect and not line:find("^ ?%(%d%) set") then
            -- "(3 Min Cooldown)", "(1 Min, 30 Sec Cooldown)"
            local wait = 0
            for part in line:gmatch("%b()") do
                if part:find("cooldown") then
                    for n, unit in part:gmatch("([%d%.]+) (%a+)") do wait = wait + tonumber(n) * (unit:find("^hour") and 3600 or unit:find("^min") and 60 or 1) end
                end
            end
            if wait == 0 then wait = 180 end
            line = line:gsub("%b()", "")
            -- Who it's stronger against, or the only ones it works on.
            local vs, times, only
            for words, word in line:gmatch("(%d*) ?times as much damage to ([^%.]+)") do vs, times = KindsIn(word), tonumber(words) or 2 end
            for how, n in pairs(TIMES) do
                local who = not vs and (line:match(how .. " [^%.]-to ([^%.]+)") or line:match(how .. " against ([^%.]+)") or line:match(how .. " vs%.? ([^%.]+)") or line:match(how .. " versus ([^%.]+)"))
                if who and KindsIn(who) then vs, times = KindsIn(who), n end
            end
            if not vs then
                local who = line:match("against ([^%.,]+)") or line:match("when fighting ([^%.,]+)") or line:match("damage done to ([^%.,]+) by") or line:match("only [%a ]-on ([^%.,]+)")
                if who and KindsIn(who) then vs, only = KindsIn(who), true end
            end
            local struck = line:find("when struck") or line:find("to the attacker") or line:find("to attackers")
            local lasts = Seconds(line, "for") or Seconds(line, "lasts") or Seconds(line, "over") or 0
            local pct = tonumber(line:match("([%d%.]+)%% chance"))
            local rate = use and 60 / wait or pct and SWINGS * pct / 100 or PROCS -- times a minute
            local up = use and math.min(1, lasts / wait) or 1                     -- how much of the time a bonus is on
            if not use and lasts > 0 and line:find("chance") then up = math.min(1, rate * lasts / 60) end
            local cast = line:find("spell ?cast") or line:find("harmful spell")
            local hit = line:find("on hit") or line:find("melee") or line:find("ranged") or line:find("striking") or line:find("your attacks")
            local role = not use and (cast and not hit and "spell" or hit and not cast and "attack") or nil
            local function Add(per, school, how)
                if per and per > 0 then table.insert(all, { per = per, school = school, vs = vs, times = times, only = only, role = how or role }) end
            end

            local found = false
            -- Damage of its own: "69 to 81 arcane damage", "150 fire damage", "60 damage".
            if not struck and not line:find("absorb") and not line:find("damage taken") and not line:find("reduces? ") then
                local low, high, words = line:match("(%d+) to (%d+) ([%a ]-)damage")
                if not low then low, words = line:match("(%d+) ([%a ]-)damage") end
                if low and #words < 24 and not words:find("attack power") and not words:find("magical") and not words:find(" and ") then
                    local each = (tonumber(low) + (tonumber(high) or tonumber(low))) / 2
                    local every = Seconds(line, "every")
                    local ticks = every and lasts > every and lasts / every or 1
                    Add(each * ticks * rate, words:find("shadowflame") and 36 or SchoolIn(words) or 1)
                    found = true
                end
            end
            -- Attack power, strength, agility: 14 attack power is one damage a second.
            local ap = line:match("%+?(%d+) [%a ]-attack power") or line:match("attack power[%a ]- by (%d+)")
            if ap then Add(ap / 14 * 60 * up, nil, "attack"); found = true end
            for stat, worth in pairs({ strength = 2, agility = 1.5 }) do
                local n = line:match("%+(%d+) " .. stat) or line:match(stat .. " by (%d+)")
                if n then Add(n * worth / 14 * 60 * up, nil, "attack"); found = true end
            end
            -- Spell damage: about a third of a point a second for each point.
            local sp = line:match("up to (%d+)") or line:match("spell damage[%a ]- by (%d+)") or line:match("%+(%d+) spell damage") or line:match("%+(%d+) spell power")
            if sp and line:find("damage") and not line:find("healing done by [%a ]*spells") or sp and line:find("damage and healing") or sp and line:find("spell power") then
                local school = line:match("done by ([%a ]+) spells")
                Add(sp / 3 * 60 * up, school and SchoolIn(school), "spell"); found = true
            end
            -- Crit, hit and speed are worth a share of everything you do.
            local crit = tonumber(line:match("critical [%a ]- by ([%d%.]+)%%") or line:match("crit[%a ]- by ([%d%.]+)%%"))
                or tonumber(line:match("%+(%d+) crit") or line:match("critical strike rating by (%d+)") or "x") and (tonumber(line:match("%+(%d+) crit") or line:match("rating by (%d+)"))) / 10
            local aim = tonumber(line:match("chance to hit[%a ]- by ([%d%.]+)%%")) or tonumber(line:match("%+(%d+) hit") or "x") and tonumber(line:match("%+(%d+) hit")) / 10
            local speed = tonumber(line:match("speed[%a ]- by ([%d%.]+)%%") or line:match("haste[%a ]- by ([%d%.]+)%%"))
            if speed and line:find("movement") or speed and line:find("mount") or speed and line:find("run speed") then speed = nil end
            local share = (crit or 0) + (aim or 0) + (speed or 0) * .6 + (line:find("extra attack") and (pct or 2) * .5 or 0)
            if share > 0 then
                Add(share / 100 * up, nil, line:find("spell") and not line:find("melee") and "spell" or (line:find("melee") or line:find("ranged") or line:find("extra attack") or line:find("attack speed")) and "attack" or nil)
                if up > 0 then all[#all].share = true end -- a use with no time given adds nothing
                found = true
            end
            if not found and not struck and line:find("damage") and line:find("summon") then all.unknown = true end
        end
    end
    return all
end

-- Fire or arcane? "attack" for weapons, "spell" for casters.
function D.Role()
    local _, class
    if UnitClass then _, class = UnitClass("player") end
    if class == "MAGE" or class == "WARLOCK" or class == "PRIEST" then return "spell" end
    if class == "HUNTER" or class == "ROGUE" or class == "WARRIOR" then return "attack" end
    local most = 0
    for i = 2, 7 do most = math.max(most, GetSpellBonusDamage and tonumber(Plain(GetSpellBonusDamage(i))) or 0) end
    local base, plus, minus
    if UnitAttackPower then base, plus, minus = UnitAttackPower("player") end
    local power = (Plain(base) or 0) + (Plain(plus) or 0) + (Plain(minus) or 0)
    return most > power * .4 and "spell" or "attack"
end

local function ShareOf(who, kinds)
    local sum = 0
    for _, kind in ipairs(kinds) do sum = sum + (who[kind] or 0) end
    return math.min(100, sum) / 100
end

local function ImmuneShare(immune, school)
    if not school or school == 1 then return 0, nil end
    local least, name = nil, nil
    for _, s in ipairs(BITS) do -- two schools at once only fail against someone immune to both
        if Has(school, s[2]) and (not least or (immune[s[1]] or 0) < least) then least, name = immune[s[1]] or 0, s[1] end
    end
    return (least or 0) / 100, name
end

-- Damage a minute here, and the main reason. here = { who = {type = percent}, immune = {school = percent}, role, level }
function D.Worth(effects, here)
    local sum, full, lost, why, best = 0, 0, {}, nil, 0
    for _, e in ipairs(effects or {}) do
        local per = e.per * (e.share and D.SIXTY * (math.min(60, here.level or 60) / 60) ^ 2 or 1)
        if e.role and e.role ~= here.role then per = 0 end
        local match = e.vs and ShareOf(here.who, e.vs) or 0
        local bonus = e.only and match or e.vs and 1 + (e.times - 1) * match or 1
        local gone, name = ImmuneShare(here.immune, e.school)
        full = full + per * bonus
        sum = sum + per * bonus * (1 - gone)
        if name and gone > 0 then lost[name] = (lost[name] or 0) + per * bonus * gone end
        if e.vs and match >= .1 and per * bonus * (1 - gone) > best then
            local top
            for _, kind in ipairs(e.vs) do if not top or (here.who[kind] or 0) > (here.who[top] or 0) then top = kind end end
            best, why = per * bonus * (1 - gone), { kind = top, times = e.times, only = e.only, share = here.who[top] }
        end
    end
    for name, much in pairs(lost) do
        if full > 0 and much / full >= .2 and much > best then best, why = much, { immune = name, share = math.floor(here.immune[name] + .5), loss = much / full } end
    end
    return sum, why
end

---------------------------------------------------------------- what you're fighting

-- Which groups an enemy is in, from what the game lets us see of it.
local groupOf
function D.Who(kind, id, name)
    if not groupOf then
        groupOf = {}
        for group, list in pairs(P.groups) do for _, n in ipairs(list) do groupOf[n] = group end end
    end
    local who = {}
    if kind and KINDS[kind:lower()] then who[KINDS[kind:lower()]] = true end
    if id and groupOf[id] then who[groupOf[id]] = true return who end
    if name and kind then
        local plain = " " .. name:lower():gsub("[^%a']", " ") .. " "
        local seen = kind == "Not specified" and "None" or kind
        for group, words in pairs(P.words) do
            if words.types:find(seen, 1, true) then
                for _, word in ipairs(words) do
                    if plain:find(" " .. word .. " ", 1, true) or plain:find(" " .. word .. "s ", 1, true) then who[group] = true end
                end
            end
        end
        if plain:find(" dark iron ", 1, true) and kind == "Humanoid" then who.Dwarf = true end
        if plain:find(" burning blade ", 1, true) and kind == "Humanoid" then who.Orc = true end
    end
    return who
end

local KEEP = 12 -- how many of your last enemies count
D.seen = {}     -- newest last: { who = {}, known = true if the game told us its type, hit = {}, immune = {} }

function D.Forget() wipe(D.seen); D.target = nil; D.changed = true end

-- db.cant remembers what single enemies turned out to be immune to.
function D.NewTarget(cant)
    D.target = nil
    if not UnitExists or not UnitExists("target") or not Plain(UnitCanAttack("player", "target")) or Plain(UnitIsPlayer("target")) then return end
    local kind, name = Plain(UnitCreatureType("target")), Plain(UnitName("target"))
    if kind == "Critter" or kind == "Totem" then return end
    local guid = Plain(UnitGUID and UnitGUID("target"))
    local id = guid and tonumber((select(6, strsplit("-", guid))))
    D.target = { who = D.Who(kind, id, name), known = kind ~= nil, id = id, guid = guid, hit = {}, immune = {} }
    for _, s in ipairs(BITS) do if id and (Has(P.cant[id], s[2]) or cant and Has(cant[id], s[2])) then D.target.immune[s[1]] = true end end
end

-- The game's own "Immune" over your target. Only the kind of damage and the word are read, never the amount.
function D.Combat(event, school, cant)
    local t = D.target
    event, school = Plain(event), Plain(school)
    if not t or not event or not school then return end
    if event ~= "WOUND" and event ~= "IMMUNE" then return end
    if not t.counted then
        t.counted = true
        local twin
        for _, old in ipairs(D.seen) do if t.guid and old.guid == t.guid then twin = old end end
        if twin then D.target, t = twin, twin else table.insert(D.seen, t) end
        if #D.seen > KEEP then table.remove(D.seen, 1) end
        D.changed = true
    end
    if school == 1 then
        if event == "IMMUNE" then t.shield = true end -- immune to everything for a moment, which says nothing about its kind
        return
    end
    for _, s in ipairs(BITS) do
        if school == s[2] then
            if event == "WOUND" then
                if t.immune[s[1]] then D.changed = true end
                t.hit[s[1]], t.immune[s[1]] = true, nil
            elseif not t.hit[s[1]] and not t.shield and not t.immune[s[1]] then
                t.immune[s[1]], D.changed, D.fresh = true, true, s[1]
                if t.id and cant and not Has(cant[t.id], s[2]) then cant[t.id] = (cant[t.id] or 0) + s[2] end
            end
        end
    end
end

-- The mix of enemies where you are: the dungeon's list, corrected by what you've fought there. Outdoors, only what you've fought.
function D.Here(map, role, level)
    local base = P.list[map or 0]
    local here = { who = {}, immune = {}, role = role, level = level, name = base and base.name, sure = base ~= nil }
    local weigh = base and 12 or 0 -- the list counts as much as a dozen enemies
    local n, known = #D.seen, 0
    local who, immune, tested = {}, {}, {}
    for _, t in ipairs(D.seen) do
        if t.known then
            known = known + 1
            for kind in pairs(t.who) do who[kind] = (who[kind] or 0) + 1 end
        end
        for s in pairs(t.immune) do if not t.shield then immune[s] = (immune[s] or 0) + 1; tested[s] = (tested[s] or 0) + 1 end end
        for s in pairs(t.hit) do tested[s] = (tested[s] or 0) + 1 end
    end
    if base then
        for kind, share in pairs(base.who) do here.who[kind] = share * weigh / (weigh + known) end
        for s, share in pairs(base.immune) do here.immune[s] = share * weigh / (weigh + (tested[s] or 0)) end
    end
    if known > 0 then for kind, c in pairs(who) do here.who[kind] = (here.who[kind] or 0) + 100 * c / (weigh + known) end end
    for s, c in pairs(immune) do -- outdoors, enemies you never hit with it count as fine
        here.immune[s] = (here.immune[s] or 0) + 100 * c / (base and weigh + tested[s] or math.max(n, 1))
    end
    here.count = n
    if not base and n > 0 then
        local top, most = nil, 0
        for kind, share in pairs(here.who) do
            local narrow = P.groups[kind] or P.words[kind] -- "Naga" says more than "Humanoid"
            if share >= 50 and share + (narrow and 30 or 0) > most then top, most = kind, share + (narrow and 30 or 0) end
        end
        here.main = top
    end
    return here
end

-- The types a player can pick, for farming one kind of enemy.
D.KINDS = { "Beast", "Demon", "Dragonkin", "Elemental", "Giant", "Humanoid", "Mechanical", "Undead",
    "Aquatic", "Dinosaur", "Dwarf", "Elf", "Furbolg", "Gnome", "Murloc", "Naga", "Ogre", "Orc", "Plant", "Satyr", "Troll", "Worgen" }

-- As if everyone here were of one kind. What you've found them immune to still counts.
function D.Only(kind, role, level)
    local here = D.Here(nil, role, level)
    here.who = { [kind] = 100 }
    local words = P.words[kind]
    local main = words and words.types:match("^%a+")
    if main then here.who[main] = 100 end
    here.main, here.picked = kind, true
    return here
end

-- Does this trinket do something extra to that kind, by name?
function D.MadeFor(effects, kind)
    for _, e in ipairs(effects or {}) do for _, k in ipairs(e.vs or {}) do if k == kind then return true end end end
    return false
end
