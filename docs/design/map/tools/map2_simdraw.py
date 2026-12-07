# Lobang! map 1 (v3): draws the three characters' runs (from map2_sim.py) as one picture.
import json, sys
import map2_layout as M
import map2_draw as D
from map2_draw import T, R

GO = '#1f5fc4'; BACK = '#b06a00'
runs = json.load(open(sys.argv[1]))
sc = 0.9
CX0, CX1 = 32, 900                      # crop: blue half and the court
PW, PH = (CX1 - CX0) * sc, 672 * sc
mx, my = 50, 110
W, H = 1420, int(my + 3 * (PH + 46) + 40)
TEXT = {
    'Agile': ['Go: {go} s. Snakes through the middle route and squeezes', 'through the slit in the gold hall\'s west wall. No door, no waiting.',
            'Back: {back} s. Out through the same slit, snaking home.', '',
            'Key point: the door cannot stop it, so it always arrives first.', 'But it cannot break any wall, so this snake path never changes.'],
    'Mid': ['Go: {go} s (incl. 0.15 s knock). Snakes down', 'the middle, taps the corner door, goes in once it swings.',
            'Back: {back} s. Same way out, taps the hinge', 'to shut the door behind it, then snakes home.',
            'Alternative: plaza route both ways (speed strip, along the pit),', 'no door needed.'],
    'Heavy': ['Go: {go} s. Rams straight through the first brick wall,', 'goes around the second, smashes the thick wall on the run.',
            'Back: {back} s. Straight home through the hole it made.', '',
            'Key point: slowest runner, but its straight road beats Mid.', 'Anyone can use that road, and the door stops locking.'],
}
SIZE = {'Agile': 'size 18, empty 235, 1 gold 142', 'Mid': 'size 28, empty 215, 1 gold 142', 'Heavy': 'size 38, empty 185, 1 gold 124'}
g = []
for n, run in enumerate(runs):
    y0 = my + n * (PH + 46)
    inner = [D.plan(text=False, removed=tuple(run['removed']), door_state=run['door'], slots=False)]
    pts = lambda p: ' '.join(f'{x:.0f},{y:.0f}' for x, y in p)
    inner.append(f'<polyline points="{pts(run["back"])}" fill="none" stroke="{BACK}" stroke-width="5" stroke-dasharray="12 7" stroke-linejoin="round" opacity="0.9"/>')
    inner.append(f'<polyline points="{pts(run["go"])}" fill="none" stroke="{GO}" stroke-width="4.5" stroke-linejoin="round" opacity="0.95"/>')
    for k, (x, y) in run['back_marks']:
        inner.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="10.5" fill="{BACK}" stroke="#fff" stroke-width="1.5"/>' + T((round(x), round(y) + 4.5), str(k), 12.5, '#fff', weight='bold'))
    for k, (x, y) in run['go_marks']:
        inner.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="10.5" fill="#fff" stroke="{GO}" stroke-width="2.2"/>' + T((round(x), round(y) + 4.5), str(k), 12.5, GO, weight='bold'))
    gx, gy = 716, 448
    inner.append(f'<rect x="{gx-9}" y="{gy-9}" width="18" height="18" fill="#ffcd53" stroke="#7a5a00" stroke-width="2" transform="rotate(45 {gx} {gy})"/>')
    sx, sy = M.SPAWN_B
    inner.append(f'<circle cx="{sx}" cy="{sy}" r="{run["r"]}" fill="{D.BLUE}" stroke="#fff" stroke-width="2"/>')
    if run['pause']:
        (px, py), label = run['pause']
        inner.append(f'<circle cx="{px:.0f}" cy="{py:.0f}" r="15" fill="none" stroke="#b02a2a" stroke-width="2.5"/>')
        w = 8 * len(label) + 14
        inner.append(f'<rect x="{px - w - 20:.0f}" y="{py - 11:.0f}" width="{w}" height="22" rx="4" fill="#fff" stroke="#b02a2a" stroke-width="1.2"/>' + T((px - 20 - w / 2, py + 5), label, 13, '#b02a2a', weight='bold'))
    g.append(f'<clipPath id="p{n}"><rect x="{CX0}" y="112" width="{CX1 - CX0}" height="672"/></clipPath>')
    g.append(f'<g transform="translate({mx},{y0}) scale({sc}) translate({-CX0},-112)"><g clip-path="url(#p{n})">{"".join(inner)}</g><rect x="{CX0}" y="112" width="{CX1 - CX0}" height="672" fill="none" stroke="#1b1b1b" stroke-width="2.5"/></g>')
    tx = mx + PW + 34
    g.append(T((tx, y0 + 30), run['name'], 26, '#000', anchor='start', weight='bold'))
    g.append(T((tx + 110, y0 + 30), SIZE[run['name']], 15, '#666', anchor='start'))
    yy = y0 + 76
    for k, line in enumerate(TEXT[run['name']]):
        if line:
            col = GO if k < 2 else (BACK if k < 4 else '#333')
            g.append(T((tx, yy), line.format(go=run['go_t'], back=run['back_t']), 16.5, col, anchor='start', weight='bold' if k in (0, 2) else 'normal'))
        yy += 28 if k % 2 == 0 else 40
    lead = round(run['back_t'] - run['chase_t'], 1)
    g.append(T((tx, yy + 8), f'An empty-handed chaser of the same type needs {run["chase_t"]} s on this path,', 15, '#666', anchor='start'))
    g.append(T((tx, yy + 32), f'so a carrier needs about {lead} s head start.', 15, '#666', anchor='start'))
# legend
lx, ly = mx, 78
leg = [f'<line x1="{lx}" y1="{ly}" x2="{lx+46}" y2="{ly}" stroke="{GO}" stroke-width="4.5"/>', f'<circle cx="{lx+66}" cy="{ly}" r="10.5" fill="#fff" stroke="{GO}" stroke-width="2.2"/>' + T((lx + 66, ly + 4.5), '2', 12.5, GO, weight='bold'),
       T((lx + 86, ly + 5), 'Empty-handed; number = seconds', 15, '#333', anchor='start'),
       f'<line x1="{lx+420}" y1="{ly}" x2="{lx+466}" y2="{ly}" stroke="{BACK}" stroke-width="5" stroke-dasharray="12 7"/>', f'<circle cx="{lx+486}" cy="{ly}" r="10.5" fill="{BACK}" stroke="#fff" stroke-width="1.5"/>' + T((lx + 486, ly + 4.5), '2', 12.5, '#fff', weight='bold'),
       T((lx + 506, ly + 5), 'Carrying 1 gold home; seconds since pickup', 15, '#333', anchor='start'),
       f'<rect x="{lx+870}" y="{ly-8}" width="16" height="16" fill="#ffcd53" stroke="#7a5a00" stroke-width="2" transform="rotate(45 {lx+878} {ly})"/>', T((lx + 896, ly + 5), 'Gold (left of the pillar)', 15, '#333', anchor='start'),
       f'<rect x="{lx+1110}" y="{ly-8}" width="34" height="16" fill="none" stroke="#b02a2a" stroke-width="1.2" stroke-dasharray="4 3"/>', T((lx + 1152, ly + 5), 'Broken wall', 15, '#333', anchor='start')]
defs = f'''<defs>
<pattern id="brick" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="8" fill="{D.BRICKC}"/><path d="M0 4 H8 M4 0 V4 M0 4 V8" stroke="#9a9a9a" stroke-width="0.8"/></pattern>
<pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="7" height="7" fill="#e8f7ee"/><line x1="0" y1="0" x2="0" y2="7" stroke="#1f7a4d" stroke-width="2.2"/></pattern>
</defs>'''
body = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="DejaVu Sans, Arial, sans-serif">
{defs}<rect width="{W}" height="{H}" fill="#fff"/>
{T((mx, 44), 'Lobang! Map v3: each body type runs to the gold and carries 1 home', 28, '#000', anchor='start', weight='bold')}
{''.join(leg)}
{''.join(g)}
{T((mx, H - 16), 'Path length / speed. Ignores charge slowdown and 8-way keyboard movement, so real play is a bit slower. Blue side only; Orange is the same rotated 180 degrees.', 14.5, '#777', anchor='start')}
</svg>'''
open(sys.argv[2], 'w', encoding='utf-8').write(f'<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{{margin:0;background:#fff}}</style></head><body>{body}</body></html>')
print(W, H)
