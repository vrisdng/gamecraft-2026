# Lobang! map 1 (v2): compute the numbers shown on the plan and write them to a JSON file.
import json, sys
from map2_layout import *

ROOMS = {'c1r1': (256, 190), 'c2r1': (416, 210), 'c3r1': (560, 180), 'nh': (768, 210), 'c1r2': (300, 448), 'c2r2': (416, 448),
         'c3r2': (576, 448), 'p1': (256, 686), 'p2': (416, 670), 'p3': (576, 670), 'court': (716, 448)}
PAIRS = {'b1': ('c1r1', 'c2r1'), 'b2': ('c2r1', 'c3r1'), 'b3': ('c1r2', 'c2r2'), 'b4': ('c2r2', 'c3r2'), 'b5': ('c1r1', 'c1r2'), 'b6': ('c3r1', 'c3r2'), 'b7': ('c1r2', 'p1'), 'b9': ('c3r2', 'p3'),
         't1': ('c3r1', 'nh'), 't2': ('c2r1', 'c2r2'), 't3': ('c3r2', 'court')}

nums = {'go': {}, 'back': {}, 'walls': {}, 'paths': {}}
for name, c in CHARS.items():
    r, v = c['r'], c['v']
    a, pa = to_court(r, doors=('plaza', 'mid'))                 # middle lane after knocking the door
    d1, p1 = trip(SPAWN_B, (250, 690), r)                       # plaza lane, out of the open south mouth
    d2, p2 = 0, []
    for q in RING:
        d, p = trip((250, 690), q, r, doors=('mid', 'mid'), removed=('t3',) if False else ())
        d2 += d / 4
        if q == RING[1]:
            p2 = p
    nums['go'][name] = {'mid': round(a / v + (0 if name == 'Heavy' else KNOCK), 1), 'plaza': round((d1 + d2) / v, 1)}
    if name == 'Mid':
        nums['paths']['mid'] = simplify(pa, 6)
        nums['paths']['plaza'] = simplify(p1 + p2, 6)
    bm, _ = from_court(r, doors=('plaza', 'mid'))
    bp, _ = from_court(r, doors=('mid', 'mid'))
    nums['back'][name] = {'mid': round(bm / c['carry'][0], 1), 'plaza': round(bp / c['carry'][0], 1),
                          'mid_px': round(bm), 'plaza_px': round(bp)}
a, _ = to_court(9, doors=('mid', 'mid'))
nums['go']['Agile']['own'] = round(a / 235, 1)
a, _ = to_court(19, doors=('mid', 'mid'), removed=('b3', 't3'))      # lunges through the first brick fin, then one hit on the thick wall
nums['go']['Heavy']['own'] = round(a / 185 - RAM_GAIN, 1)
# alley lane to the north hall once the barrel has opened the thick wall (middle character)
d, p = trip(SPAWN_B, (722, 240), 14, removed=('t1',))
nums['alley_open'] = round(d / 215, 1)
nums['paths']['alley'] = simplify(p, 6)
d, _ = trip(SPAWN_B, (722, 240), 9)
nums['alley_agile'] = round(d / 235, 1)
# what each breakable wall saves between the two rooms it separates (middle character, empty-handed)
for k, (a, b) in PAIRS.items():
    d0, _ = trip(ROOMS[a], ROOMS[b], 14, doors=('plaza', 'mid'))
    d1, _ = trip(ROOMS[a], ROOMS[b], 14, doors=('plaza', 'mid'), removed=(k,))
    nums['walls'][k] = round((d0 - d1) / 215, 1)
g0, _ = to_court(14, doors=('plaza', 'mid'))
for k in ('b3', 'b4'):
    g1, _ = to_court(14, doors=('plaza', 'mid'), removed=(k,))
    nums['walls'][k] = max(nums['walls'][k], round((g0 - g1) / 215, 1))
g2, _ = to_court(14, doors=('plaza', 'mid'), removed=('b3', 'b4'))
nums['fins_both'] = round((g0 - g2) / 215, 1)
m = nums['back']['Mid']
nums['chaser'] = round(m['plaza_px'] / 215, 1)
nums['lead'] = round(m['plaza'] - m['plaza_px'] / 215, 1)
nums['leads'] = [round(m['plaza_px'] / c - m['plaza_px'] / 215, 1) for c in CHARS['Mid']['carry']]
# ruin state: everything breakable gone
a, _ = to_court(14, skeleton=True)
b, _ = from_court(14, skeleton=True)
nums['skeleton'] = {'go': round(a / 215, 1), 'back1': round(b / 142, 1)}
sh = wall_shares()
nums['shares'] = sh
nums['breakable_pct'] = round(100 * (sh['brick'] + sh['thick']) / (sh['steel'] + sh['brick'] + sh['thick'] + sh['low']))
json.dump(nums, open(sys.argv[1], 'w'), ensure_ascii=False)
print(json.dumps({k: v for k, v in nums.items() if k != 'paths'}, ensure_ascii=False))
