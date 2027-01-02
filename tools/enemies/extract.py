"""Pulls the enemy facts Trinket Helper needs out of the CMaNGOS Classic-DB project, and nothing else.

  MYSQL="mysql -uroot" python3 tools/enemies/extract.py <their folder> <output.csv>

Loads their base file and every later correction into a throwaway database, then writes one line per enemy
in each dungeon: what it is, what it's immune to, its resistances, and how many there are.
"""
import csv, glob, gzip, os, re, shlex, subprocess, sys
src, out = sys.argv[1], sys.argv[2]
MY = shlex.split(os.environ.get('MYSQL', 'mysql -uroot')); DB = 'enemies_tmp'
MAPS = {389: 'Ragefire Chasm', 36: 'The Deadmines', 43: 'Wailing Caverns', 33: 'Shadowfang Keep', 48: 'Blackfathom Deeps', 34: 'The Stockade',
        47: 'Razorfen Kraul', 90: 'Gnomeregan', 189: 'Scarlet Monastery', 129: 'Razorfen Downs', 70: 'Uldaman', 209: "Zul'Farrak",
        349: 'Maraudon', 109: 'Sunken Temple', 230: 'Blackrock Depths', 229: 'Blackrock Spire', 429: 'Dire Maul', 329: 'Stratholme',
        289: 'Scholomance', 249: "Onyxia's Lair"}
TYPES = {1: 'Beast', 2: 'Dragonkin', 3: 'Demon', 4: 'Elemental', 5: 'Giant', 6: 'Undead', 7: 'Humanoid', 9: 'Mechanical', 10: 'None'}
SCHOOLS = ['Holy', 'Fire', 'Nature', 'Frost', 'Shadow', 'Arcane']          # bits 2, 4, 8, 16, 32, 64
def sql(text, db=DB, force=False):
    if isinstance(text, str): text = text.encode()
    return subprocess.run(MY + (['--force'] if force else []) + ['--batch', '--raw', '--skip-column-names', '--default-character-set=utf8mb4'] + ([db] if db else []), input=text, capture_output=True)
sql(f'DROP DATABASE IF EXISTS {DB}; CREATE DATABASE {DB} CHARACTER SET utf8mb4;', None).check_returncode()
base = sorted(glob.glob(os.path.join(src, 'Full_DB', '*.sql.gz')))
if not base: sys.exit('no base file')
quiet = b"SET sql_mode='', foreign_key_checks=0, unique_checks=0;\n"
r = sql(quiet + gzip.open(base[-1]).read(), force=True); print('base:', os.path.basename(base[-1]), r.stderr.decode()[:300])
bad = 0
for f in sorted(glob.glob(os.path.join(src, 'Updates', '*.sql'))):
    r = sql(quiet + open(f, 'rb').read(), force=True)
    if r.returncode or b'ERROR' in r.stderr: bad += 1
print('corrections:', len(glob.glob(os.path.join(src, 'Updates', '*.sql'))), 'of which', bad, 'had lines that did not apply')
maps = ','.join(map(str, MAPS))
q = f'''
SELECT s.map, t.Entry, t.Name, t.CreatureType, t.`Rank`, t.SchoolImmuneMask, {','.join('t.Resistance'+x for x in SCHOOLS)}, ROUND(SUM(s.w),2),
  COALESCE((SELECT BIT_OR(Value) FROM creature_immunities i WHERE i.Entry=t.Entry AND i.SetId=0 AND i.Type=2),0)
FROM (
  SELECT c.map, c.id entry, 1 w FROM creature c WHERE c.id<>0 AND c.map IN ({maps})
  UNION ALL SELECT c.map, e.entry, 1/(SELECT COUNT(*) FROM creature_spawn_entry n WHERE n.guid=c.guid) FROM creature c JOIN creature_spawn_entry e ON e.guid=c.guid WHERE c.id=0 AND c.map IN ({maps})
  UNION ALL SELECT c.map, g.Entry, 1/(SELECT COUNT(*) FROM spawn_group_entry n WHERE n.Id=p.Id) FROM creature c JOIN spawn_group_spawn p ON p.Guid=c.guid JOIN spawn_group sg ON sg.Id=p.Id AND sg.Type=0
    JOIN spawn_group_entry g ON g.Id=p.Id WHERE c.id=0 AND c.map IN ({maps}) AND NOT EXISTS (SELECT 1 FROM creature_spawn_entry n WHERE n.guid=c.guid)
) s JOIN creature_template t ON t.Entry=s.entry
WHERE t.CreatureType NOT IN (0,8,11) AND t.NpcFlags=0 AND t.Name NOT LIKE '%Trigger%' AND t.Name NOT LIKE '%Target%' AND t.Name NOT LIKE '%DND%'
GROUP BY s.map, t.Entry ORDER BY s.map, t.Entry;'''
r = sql(q.encode()); 
if r.returncode: sys.exit(r.stderr.decode()[:600])
rows = []
for line in r.stdout.decode().splitlines():
    f = line.split('\t'); name = re.sub(r'[^\w \'.,:()\-]', '', f[2])[:60]
    mask = int(f[5]) | int(f[13])
    immune = ' '.join(s for i, s in enumerate(SCHOOLS) if mask & (2 << i))
    rows.append([int(f[0]), MAPS[int(f[0])], int(f[1]), name, TYPES.get(int(f[3]), 'None'), int(f[4]), float(f[12]), immune] + [int(x) for x in f[6:12]])
with open(out, 'w', newline='') as h:
    w = csv.writer(h, lineterminator='\n'); w.writerow(['map', 'dungeon', 'creature', 'name', 'type', 'rank', 'count', 'immune'] + [s.lower() for s in SCHOOLS]); w.writerows(rows)
sql(f'DROP DATABASE {DB};', None); print('enemies:', len(rows), 'in', len({x[0] for x in rows}), 'dungeons')
