"""Makes TrinketHelper/Dungeons.lua and docs/dungeons.md: what you meet in each dungeon and what it's immune to.

  python3 tools/enemies/tags.py <enemies.csv from the branch classic-db>

Classic dungeons are counted from Classic-DB. The nine new ones and the changes Forever made aren't in there, so those
come from guides (NEW below): 60 = most enemies, 30 = many, 10 = a few. Edit NEW by hand when something better is known.
"""
import csv, os, re, sys
from collections import Counter, defaultdict
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Groups trinkets name that the game itself has no type for. First match wins; the last column limits it to one dungeon.
GROUPS = [
 ('Naga', r'^Blackfathom (Sea Witch|Myrmidon)|^Lady Sarevess'), ('Satyr', r'Satyr|^Fallenroot|^Putridus|^Wildspawn (?!Imp)|Lord Vyletongue|Zevrim Thornhoof|Alzzin|^Bazzalan'),
 ('Murloc', r'Murloc|^Blindlight|^Gelihast'), ('Aquatic', r'^Murkshallow|Crustacean|^Aku\'mai|Threshfin|Serra\'kis|Ghamoo-ra|Crocolisk|^Skum$|^Kresh$|Rotgrip|Snapjaw|Hydra'),
 ('Plant', r'Lasher|Shambler|^Verdan|Vine$|^Razorlash|Treant|^Warpwood|^Ironbark|Tendris|Old Ironbark|^Whip|^Fel Lash|^Death Lash|^Deeprot|^Cavern (Lurker|Shambler)|^Meshlok|Corrupt Force|^Petrified (Treant|Guardian)'),
 ('Troll', r'^Atal\'ai (Warrior|Witch|High|Slave|Deathwalker|Corpse)|Unliving Atal|^Jammal|^(Zolo|Gasher|Loro|Hukku|Zul\'Lor|Mijan)$|^Sandfury (?!Guardian)|Chief Ukorz|Zum\'rah|^Ruuzlu|^Antu\'sul|^Theka|^Hydromancer Vel|^Sandarr|^Zerillis|^Smolderthorn|Vosh\'gajin|^War Master Voone'),
 ('Orc', r'^Searing Blade|^Jergosh|^Scarshield (?!Worg)|^Firebrand|^Bloodaxe (?!Worg)|^Blackhand|^Bannok|^Quartermaster Zig|^Goraluk|^Targorr|^Jed Rune'),
 ('Ogre', r'^Spirestone|^Highlord Omokk|^Ghok|^Hamhock|^King Gordok|^Rhahk|^Oro Eye|^Murta'),
 ('Gnome', r'^Leprous|^Irradiated Pillager|^Holdout|^Pimgib'),
 ('Dwarf', r'^Shadowforge|^Anvilrage|^Doomforge|^Dark Iron|^Earthen|^Galgann|^Weapon Tech|Argelmach|Gerstahn|Thaurissan|Angerforge|Stilgiss|Fineous|^Arena Spec|^Houndmaster Greb|^Bruegal'),
 ('Worgen', r'^Shadowfang|^Son of Arugal|^Rethilgore|^Razorclaw|^Wolf Master|^Odo'), ('Dinosaur', r'Diemetradon'), ('Elf', r'^Highborne|^Eldreth(?! Darter)|^Lethtendris|^Skeletal High|^Rotting High|Kalendris|^Illyanna|^Tsu\'zee'),
]
LEVELS = {389:'13-18',36:'17-26',43:'17-24',33:'22-30',48:'24-32',34:'24-32',47:'29-38',90:'29-38',189:'34-45',129:'37-46',70:'41-51',209:'44-54',349:'46-55',109:'50-56',230:'52-60',229:'55-60',429:'55-60',329:'58-60',289:'58-60',249:'60'}
NEW = {  # map: name, levels, {who: how many}, {immune to: how many}, note
 3065: ('The Hall of Thanes', '13-18', {'Humanoid': 60, 'Dwarf': 60, 'Undead': 30, 'Elemental': 10}, {}, 'Magmatus, one boss, is a fire elemental. Nobody says whether fire works on him.'),
 2999: ('Ruins of Lordaeron', '15-20', {'Undead': 60}, {}, ''),
 2998: ('Excavation Site: Wetlands', '24-29', {'Beast': 60, 'Dinosaur': 30, 'Humanoid': 30, 'Orc': 30, 'Aquatic': 10, 'Elemental': 10}, {}, 'Raptors are counted as dinosaurs and crocolisks as aquatic. Not checked against the trinkets yet.'),
 2959: ('City of Dalaran', '28-33', {'Elemental': 60, 'Undead': 30, 'Mechanical': 10}, {'Arcane': 60}, 'Seven guides agree that most enemies take no arcane damage. The undead in the sewers may be the exception.'),
 2970: ('The Drowned City', '35-40', {'Humanoid': 60, 'Naga': 30, 'Troll': 30, 'Undead': 30, 'Aquatic': 10, 'Murloc': 10, 'Elemental': 10}, {}, 'Many of the trolls are undead.'),
 3039: ("Krol'dok Stronghold", '40-45', {'Humanoid': 60, 'Ogre': 60, 'Beast': 10}, {}, "Ogres, Twilight's Hammer and gnolls."),
 2994: ('Alcaz Prison', '48-53', {'Humanoid': 60, 'Naga': 30, 'Beast': 10, 'Dragonkin': 10}, {}, 'The last boss, Blazeroar, is a dragon.'),
 2974: ('Blackmaw Hold', '55-60', {'Humanoid': 60, 'Furbolg': 60, 'Demon': 30, 'Satyr': 30, 'Beast': 10, 'Undead': 10, 'Plant': 10}, {}, ''),
 3001: ("The Shaper's Terrace", '58-60', {'Beast': 60, 'Dinosaur': 60, 'Elemental': 30, 'Plant': 10, 'Giant': 10}, {}, 'Bolt, one boss, is immune to nature. Cinder and the fire elementals may shrug off fire.'),
}
BOSSES = {  # the raids: percent of the bosses, from classicwowforever.com. Nothing known about the enemies between them.
 3052: ('The Barrow Deeps', '60', {'Humanoid': 30, 'Demon': 20, 'Beast': 20, 'Giant': 10, 'Elemental': 10}, {}, 'Counted from ten boss fights, not the enemies between them. The demons are Ravus and Darlissa, and Umbrinoth.'),
 2981: ('Hyjal Summit', '60', {'Humanoid': 62, 'Undead': 15, 'Elemental': 15, 'Dragonkin': 15, 'Giant': 8}, {}, 'Counted from thirteen boss fights, not the enemies between them. Time-Lost Battalion counts as humanoid, dragonkin and giant.'),
}
LOW = 5          # leave out anything rarer than this, in percent
IMMUNE = ('Fire', 'Arcane', 'Nature', 'Frost', 'Shadow', 'Holy')
n, who, imm, who_imm, ids = Counter(), defaultdict(Counter), defaultdict(Counter), defaultdict(lambda: defaultdict(set)), {}
names = {}
for r in csv.DictReader(open(sys.argv[1])):
    m, c = int(r['map']), float(r['count']); names[m] = r['dungeon']; n[m] += c
    if r['type'] != 'None': who[m][r['type']] += c
    for g, rx in GROUPS:
        if re.search(rx, r['name']): who[m][g] += c; ids[int(r['creature'])] = g; break
    for s in r['immune'].split(): imm[m][s] += c; who_imm[m][s].add(r['name'])
def share(c, m): return {k: round(100*v/n[m]) for k, v in c.most_common() if 100*v/n[m] >= LOW}
D = {m: (names[m], LEVELS[m], share(who[m], m), share(imm[m], m), '', False) for m in names}
for m, v in NEW.items(): D[m] = (*v, 'guide')
for m, v in BOSSES.items(): D[m] = (*v, 'bosses')
order = sorted(D, key=lambda m: [int(x) for x in D[m][1].split('-')][:1] + [D[m][0]])
q = lambda s: '"' + s.replace('"', '\\"') + '"'
tab = lambda t: '{ ' + ', '.join(f'{k} = {v}' for k, v in t.items()) + ' }' if t else '{}'
# Words in an enemy's name that give its group away, out in the world and for enemies Classic didn't have.
# The type keeps a Blackrock Worg from counting as an orc. None = the game says "Not specified".
WORDS = {
 'Naga': ('Humanoid', "naga strashaz spitelash wrathtail slitherblade daggerspine hatecrest stormscale brinescale"),
 'Satyr': ('Demon', "satyr bleakheart jadefire legashi haldarr xavian hatefury felmusk fallenroot putridus wildspawn"),
 'Murloc': ('Humanoid', "murloc bluegill saltscale mudsnout greymist mirefin blindlight puddlejumper"),
 'Troll': ('Humanoid Undead', "troll bloodscalp skullsplitter vilebranch witherbark mossflayer sandfury smolderthorn atal'ai frostmane gurubashi hakkari zandalar shadowtooth winterax"),
 'Orc': ('Humanoid', "orc blackrock dragonmaw bloodaxe firebrand blackhand scarshield"),
 'Ogre': ('Humanoid', "ogre boulderfist mo'grosh dustbelcher gordunni gordok krol'dok spirestone dunemaul stonemaul crushridge deadwind"),
 'Gnome': ('Humanoid', "gnome leprous"), 'Dwarf': ('Humanoid', "dwarf shadowforge anvilrage doomforge earthen"),
 'Worgen': ('Humanoid', "worgen shadowfang nightbane moonrage"),
 'Furbolg': ('Humanoid', "furbolg timbermaw blackmaw gnarlpine thistlefur foulweald deadwood winterfall blackwood"),
 'Dinosaur': ('Beast', "raptor ravasaur devilsaur pterrordax diemetradon stegodon titanosaur direhorn riptooth"),
 'Plant': ('Elemental None', "lasher bloodpetal treant shambler tangler"),
 'Aquatic': ('Beast', "crab crustacean crawler makrura threshadon shark crocolisk snapjaw turtle hydra thresher"),
 'Elf': ('Humanoid Undead', "highborne eldreth elf elven"),
}
BIT = {'Holy': 2, 'Fire': 4, 'Nature': 8, 'Frost': 16, 'Shadow': 32, 'Arcane': 64}
lua = ['-- Made by tools/enemies/tags.py. Don\'t edit by hand.', '-- list: what you meet in each dungeon, in percent of its enemies, and what share of them is immune to a kind of damage.',
       '-- guide = true: from guides, so 60 means most, 30 many and 10 a few. bosses = true: percent of the bosses.', '-- The rest is counted from old Classic.',
       'TrinketHelperPlaces = { list = {']
for m in order:
    a, lv, w, i, _, g = D[m]; lua.append(f'  [{m}] = {{ name = {q(a)}, who = {tab(w)}, immune = {tab(i)}{f", {g} = true" if g else ""} }},')
lua += ['}, groups = { -- enemies in a group the game has no type for']
by = defaultdict(list)
for k, g in ids.items(): by[g].append(k)
for g in sorted(by): lua.append(f'  {g} = {{ {", ".join(map(str, sorted(by[g])))} }},')
lua += ['}, words = { -- the same, from words in the name']
for g, (t, w) in WORDS.items(): lua.append(f'  {g} = {{ types = {q(t)}, {", ".join(q(x) for x in w.split())} }},')
lua += ['}, cant = { -- what single enemies are immune to: fire 4, nature 8, frost 16, shadow 32, arcane 64']
line = [f'[{int(r["creature"])}] = {sum(BIT[s] for s in r["immune"].split())}' for r in csv.DictReader(open(sys.argv[1])) if r['immune']]
for k in range(0, len(line), 10): lua.append('  ' + ', '.join(line[k:k+10]) + ',')
lua += ['} }', '']
open(os.path.join(ROOT, 'TrinketHelper', 'Dungeons.lua'), 'w').write('\n'.join(lua))
words = lambda t, g: ', '.join(f'{k} ({ {60:"most",30:"many",10:"a few"}[v] if g == 'guide' else str(v)+"%"})' for k, v in t.items()) or 'none known'
md = ['# What you meet in each dungeon', '', 'Made by `tools/enemies/tags.py`. Percentages are counted from old Classic, and Forever may have changed some. Words such as "most" come from player guides.', 'Groups such as Naga or Dwarf are also counted in their main type, so the numbers add up to more than 100%.', '', '| Dungeon | Level | Enemies | Immune to | Source |', '|---|---|---|---|---|']
for m in order:
    a, lv, w, i, _, g = D[m]; md.append(f'| {a} | {lv} | {words(w, g)} | {words(i, g)} | { {"guide":"Guides","bosses":"Guides, bosses only"}.get(g, "Classic")} |')
md += ['', '## Notes', ''] + [f'- **{D[m][0]}:** {D[m][4]}' for m in order if D[m][4]] + ['', '## Who is immune (Classic)', '']
for m in order:
    for s in who_imm.get(m, {}): md.append(f'- **{names[m]}, {s.lower()}:** {", ".join(sorted(who_imm[m][s]))}')
open(os.path.join(ROOT, 'docs', 'dungeons.md'), 'w').write('\n'.join(md) + '\n')
print(len(D), 'dungeons,', len(ids), 'grouped enemies')
