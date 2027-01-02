-- Made by tools/enemies/tags.py. Don't edit by hand.
-- What you meet in each dungeon, in percent of its enemies, and what share of them is immune to a kind of damage.
-- guide = true: from guides, so 60 means most, 30 many and 10 a few. bosses = true: percent of the bosses.
-- The rest is counted from old Classic.
local _, TH = ...
TH = type(TH) == "table" and TH or {}
TH.Dungeons = {
  [389] = { name = "Ragefire Chasm", who = { Humanoid = 82, Orc = 47, Elemental = 10, Beast = 8 }, immune = { Nature = 10 } },
  [3065] = { name = "The Hall of Thanes", who = { Humanoid = 60, Dwarf = 60, Undead = 30, Elemental = 10 }, immune = {}, guide = true },
  [2999] = { name = "Ruins of Lordaeron", who = { Undead = 60 }, immune = {}, guide = true },
  [36] = { name = "The Deadmines", who = { Humanoid = 99 }, immune = {} },
  [43] = { name = "Wailing Caverns", who = { Beast = 35, Plant = 28, Humanoid = 26, Elemental = 9, Aquatic = 6 }, immune = {} },
  [33] = { name = "Shadowfang Keep", who = { Humanoid = 46, Worgen = 45, Undead = 35, Beast = 18 }, immune = { Shadow = 9, Frost = 5 } },
  [48] = { name = "Blackfathom Deeps", who = { Humanoid = 62, Aquatic = 29, Naga = 27, Beast = 26, Demon = 12, Satyr = 12, Murloc = 10 }, immune = {} },
  [2998] = { name = "Excavation Site: Wetlands", who = { Beast = 60, Dinosaur = 30, Humanoid = 30, Orc = 30, Aquatic = 10, Elemental = 10 }, immune = {}, guide = true },
  [34] = { name = "The Stockade", who = { Humanoid = 100 }, immune = {} },
  [2959] = { name = "City of Dalaran", who = { Elemental = 60, Undead = 30, Mechanical = 10 }, immune = { Arcane = 60 }, guide = true },
  [90] = { name = "Gnomeregan", who = { Humanoid = 72, Gnome = 50, Mechanical = 23, Dwarf = 9 }, immune = {} },
  [47] = { name = "Razorfen Kraul", who = { Humanoid = 69, Beast = 29 }, immune = {} },
  [189] = { name = "Scarlet Monastery", who = { Humanoid = 77, Undead = 21 }, immune = {} },
  [2970] = { name = "The Drowned City", who = { Humanoid = 60, Naga = 30, Troll = 30, Undead = 30, Aquatic = 10, Murloc = 10, Elemental = 10 }, immune = {}, guide = true },
  [129] = { name = "Razorfen Downs", who = { Undead = 92, Humanoid = 8 }, immune = {} },
  [3039] = { name = "Krol'dok Stronghold", who = { Humanoid = 60, Ogre = 60, Beast = 10 }, immune = {}, guide = true },
  [70] = { name = "Uldaman", who = { Humanoid = 76, Dwarf = 42, Beast = 18, Elemental = 6 }, immune = {} },
  [209] = { name = "Zul'Farrak", who = { Humanoid = 63, Troll = 61, Beast = 35 }, immune = {} },
  [349] = { name = "Maraudon", who = { Beast = 39, Plant = 21, Demon = 20, Elemental = 9, Satyr = 9, Aquatic = 7, Dinosaur = 6 }, immune = {} },
  [2994] = { name = "Alcaz Prison", who = { Humanoid = 60, Naga = 30, Beast = 10, Dragonkin = 10 }, immune = {}, guide = true },
  [109] = { name = "Sunken Temple", who = { Troll = 37, Beast = 29, Dragonkin = 22, Undead = 14, Humanoid = 13, Demon = 10, Elemental = 7 }, immune = {} },
  [230] = { name = "Blackrock Depths", who = { Humanoid = 78, Dwarf = 72, Elemental = 11, Demon = 10 }, immune = { Fire = 8 } },
  [2974] = { name = "Blackmaw Hold", who = { Humanoid = 60, Furbolg = 60, Demon = 30, Satyr = 30, Beast = 10, Undead = 10, Plant = 10 }, immune = {}, guide = true },
  [229] = { name = "Blackrock Spire", who = { Humanoid = 76, Orc = 56, Troll = 14, Beast = 14, Dragonkin = 10, Ogre = 6 }, immune = {} },
  [429] = { name = "Dire Maul", who = { Elemental = 49, Plant = 36, Beast = 19, Undead = 18, Elf = 17, Demon = 11, Satyr = 8 }, immune = { Nature = 19, Arcane = 14 } },
  [289] = { name = "Scholomance", who = { Undead = 63, Humanoid = 30, Dragonkin = 7 }, immune = { Fire = 15, Nature = 15, Frost = 15, Shadow = 15, Arcane = 15 } },
  [329] = { name = "Stratholme", who = { Undead = 69, Humanoid = 31 }, immune = {} },
  [3001] = { name = "The Shaper's Terrace", who = { Beast = 60, Dinosaur = 60, Elemental = 30, Plant = 10, Giant = 10 }, immune = {}, guide = true },
  [2981] = { name = "Hyjal Summit", who = { Humanoid = 62, Undead = 15, Elemental = 15, Dragonkin = 15, Giant = 8 }, immune = {}, bosses = true },
  [249] = { name = "Onyxia's Lair", who = { Dragonkin = 100 }, immune = { Fire = 20 } },
  [3052] = { name = "The Barrow Deeps", who = { Humanoid = 30, Demon = 20, Beast = 20, Giant = 10, Elemental = 10 }, immune = {}, bosses = true },
}
-- Enemies that belong to a group the game has no type for.
TH.Groups = {
  Aquatic = { 3653, 3674, 4815, 4821, 4822, 4823, 4824, 4825, 4827, 4829, 4830, 4887, 5053, 12207, 13596, 13599 },
  Dinosaur = { 13323 },
  Dwarf = { 1720, 4847, 4848, 4849, 6212, 6228, 7011, 7012, 7030, 7076, 7077, 7290, 7291, 7309, 7396, 7397, 8889, 8890, 8891, 8892, 8893, 8894, 8895, 8896, 8897, 8898, 8899, 8900, 8901, 8902, 8903, 8904, 8916, 8920, 8983, 9018, 9019, 9033, 9041, 9056, 9319, 9956 },
  Elf = { 11466, 11467, 11469, 11471, 11472, 11473, 11475, 11476, 11477, 11487, 11488, 14327 },
  Gnome = { 6222, 6223, 6224, 6329, 6391, 6392, 6407, 7603, 14349 },
  Murloc = { 4818, 4819, 4820, 6243 },
  Naga = { 4805, 4807, 4831 },
  Ogre = { 644, 1717, 7606, 7608, 9196, 9197, 9198, 9199, 9200, 9201, 9216, 9217, 9218, 9219, 9718, 11501 },
  Orc = { 1696, 9045, 9097, 9098, 9257, 9258, 9259, 9260, 9261, 9262, 9263, 9264, 9583, 9596, 9692, 9693, 9716, 9717, 9736, 9817, 9818, 9819, 10316, 10317, 10318, 10319, 10509, 10762, 10899, 11322, 11323, 11324, 11518 },
  Plant = { 5055, 5761, 5775, 11458, 11459, 11461, 11462, 11464, 11465, 11489, 11491, 12219, 12220, 12223, 12224, 12237, 12258, 13021, 13022, 13141, 13142, 13196, 13197, 13285, 13743, 14303 },
  Satyr = { 4798, 4799, 11451, 11452, 11453, 11454, 11455, 11456, 11457, 11490, 11492, 11519, 11790, 11791, 11792, 12236 },
  Troll = { 5256, 5259, 5267, 5270, 5271, 5273, 5648, 5649, 5650, 5710, 5712, 5713, 5714, 5715, 5716, 5717, 7246, 7247, 7267, 7271, 7272, 7274, 7795, 7797, 8127, 8318, 9236, 9237, 9239, 9240, 9241, 9265, 9266, 9267, 9268, 9269, 10080, 10082 },
  Worgen = { 2529, 3851, 3853, 3854, 3855, 3857, 3859, 3886, 3914, 3927, 4279 },
}
