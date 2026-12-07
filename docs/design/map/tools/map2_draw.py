# Lobang! map 1, wide-screen redesign (v2): graybox plan drawing (SVG in HTML). Geometry only, no art.
import json, sys
import map2_layout as M
from map2_layout import rot_r, rot_p, FLOOR, GX, GY

BLUE = '#2f6fd0'; ORANGE = '#e07a1f'
STEEL = '#2e2e2e'; THICK = '#7d7d7d'; BRICKC = '#c4c4c4'
FX, FY, FW, FH = FLOOR


def R(r, **kw):
    a = ' '.join(f'{k.replace("_", "-")}="{v}"' for k, v in kw.items())
    return f'<rect x="{r[0]}" y="{r[1]}" width="{r[2]}" height="{r[3]}" {a}/>'


def T(p, s, size=10, fill='#666', anchor='middle', weight='normal', extra=''):
    return f'<text x="{p[0]}" y="{p[1]}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" font-weight="{weight}" {extra}>{s}</text>'


def thick_rect(r):
    x, y, w, h = r
    s = R(r, fill=THICK)
    if h >= w:
        for i in (-1, 0, 1):
            s += f'<line x1="{x+w/2+i*6}" y1="{y+3}" x2="{x+w/2+i*6}" y2="{y+h-3}" stroke="#e9e9e9" stroke-width="1.6"/>'
    else:
        for i in (-1, 0, 1):
            s += f'<line x1="{x+3}" y1="{y+h/2+i*6}" x2="{x+w-3}" y2="{y+h/2+i*6}" stroke="#e9e9e9" stroke-width="1.6"/>'
    return s


def brick_rect(r):
    return R(r, fill='url(#brick)', stroke='#8f8f8f', stroke_width=0.8)


def low_rect(r, bare=False):
    if bare:
        return R(r, fill='#ffffff', stroke='#000', stroke_width=3, stroke_dasharray='6 5')
    return R(r, fill='url(#hatch)', stroke='#1f7a4d', stroke_width=1.4)


def strip_draw(r, d):
    x, y, w, h = r
    s = R(r, fill='#e6efe6', stroke='#9db59d', stroke_width=0.8)
    n = int(w // 26)
    for i in range(n):
        cx = x + 16 + i * (w - 32) / max(1, n - 1)
        k = 5 * (1 if d[0] > 0 else -1)
        s += f'<polyline points="{cx-k},{y+6} {cx+k},{y+h/2} {cx-k},{y+h-6}" fill="none" stroke="#5f8a5f" stroke-width="2"/>'
    return s


def door_draw(color, turned=False, state=None, show_arc=True):
    d = M.DOOR
    hinge = rot_p(d['hinge']) if turned else d['hinge']
    fr = {k: (rot_r(v) if turned else v) for k, v in d['frames'].items()}
    st = state or d['start']
    other = [k for k in fr if k != st][0]
    s = ''
    if show_arc:
        sx = 1 if not turned else -1
        cx, cy = hinge[0] + 12 * sx, hinge[1] - 12 * sx
        a = (cx, cy - 48 * sx); b = (cx + 48 * sx, cy)
        s += f'<path d="M {a[0]} {a[1]} A 48 48 0 0 0 {b[0]} {b[1]}" fill="none" stroke="{color}" stroke-width="1.2" stroke-dasharray="3 3" opacity="0.8"/>'
    s += R(fr[other], fill='none', stroke=color, stroke_width=1.3, stroke_dasharray='3 2')
    s += R(fr[st], fill=color)
    s += f'<circle cx="{hinge[0]}" cy="{hinge[1]}" r="8" fill="{color}" stroke="#fff" stroke-width="1.5"/>'
    return s


def plan(mode='full', door_state=None, bare=False, text=True, removed=(), slots=True):
    """mode: full | nobrick | skeleton (for the figure-ground minis)."""
    g = []
    if not bare:
        g.append(R(FLOOR, fill='#f6f5f1'))
        g.append(R(M.HOME_B, fill='#dbe7f8'))
        g.append(R(M.HOME_O, fill='#fbe5d0'))
        g.append(R(M.COURT, fill='#fff3bf'))
        g.append(R(M.SPAWN_ZONE, fill='none', stroke='#c9a400', stroke_width=1, stroke_dasharray='4 3'))
        for x in GX[1:-1]:
            g.append(f'<line x1="{x}" y1="{FY}" x2="{x}" y2="{FY+FH}" stroke="#d9d7cf" stroke-width="0.7" stroke-dasharray="2 4"/>')
        for y in GY[1:-1]:
            g.append(f'<line x1="{GX[0]}" y1="{y}" x2="{GX[-1]}" y2="{y}" stroke="#d9d7cf" stroke-width="0.7" stroke-dasharray="2 4"/>')
    else:
        g.append(R(FLOOR, fill='#ffffff'))
    for turned in (False, True):
        tr = rot_r if turned else (lambda r: r)
        tp = rot_p if turned else (lambda p: p)
        if not bare:
            for r, d in M.STRIPS:
                g.append(strip_draw(tr(r), (-d[0], -d[1]) if turned else d))
        for r in M.PITS:
            rr = tr(r)
            if bare:
                g.append(R(rr, fill='#bdbdbd'))
            else:
                g.append(R(rr, fill='#161616'))
                if text:
                    g.append(T((rr[0] + rr[2] / 2, rr[1] + rr[3] / 2 + 5), 'PIT', 13, '#eee'))
        for r in M.STEEL:
            g.append(R(tr(r), fill=STEEL if not bare else '#000'))
        for r in M.LOW:
            g.append(low_rect(tr(r), bare))
        if mode != 'skeleton':
            for k, wall in M.THICK.items():
                for r in wall:
                    if k in removed and not turned:
                        g.append(R(tr(r), fill='none', stroke='#b02a2a', stroke_width=1.2, stroke_dasharray='4 3'))
                    else:
                        g.append(thick_rect(tr(r)) if not bare else R(tr(r), fill='#000'))
        if mode == 'full':
            for k, r in M.BRICK.items():
                if k in removed and not turned:
                    g.append(R(tr(r), fill='none', stroke='#b02a2a', stroke_width=1.2, stroke_dasharray='4 3'))
                else:
                    g.append(brick_rect(tr(r)) if not bare else R(tr(r), fill='#000'))
            if not bare:
                for r in M.CRATES:
                    rr = tr(r)
                    g.append(R(rr, fill='#e9e2d3', stroke='#8b7d5c', stroke_width=1))
                    g.append(f'<path d="M {rr[0]} {rr[1]} l {rr[2]} {rr[3]} M {rr[0]+rr[2]} {rr[1]} l {-rr[2]} {rr[3]}" stroke="#8b7d5c" stroke-width="1"/>')
                for b in M.BARRELS:
                    bb = tp(b)
                    g.append(f'<circle cx="{bb[0]}" cy="{bb[1]}" r="12" fill="#fff" stroke="#b02a2a" stroke-width="2"/>')
                    g.append(T((bb[0], bb[1] + 4), 'TNT', 11, '#b02a2a'))
        if not bare and mode == 'full' and slots:
            for p in M.SLOTS + (M.FIXED_SLOTS if not turned else []):
                q = tp(p)
                g.append(R((q[0] - 22, q[1] - 22, 44, 44), fill='#f3ecfb', stroke='#7a4fb5', stroke_width=1.3, stroke_dasharray='5 4', rx=4))
                g.append(T((q[0], q[1] + 6), '?', 17, '#7a4fb5', weight='bold'))
        if not bare and text:
            for p, s in M.LABELS:
                g.append(T(tp(p), s, 12, '#8a877d'))
    for r in M.PILLARS + M.FIXED_STEEL:
        g.append(R(r, fill=STEEL if not bare else '#000'))
    if bare:
        for turned in (False, True):
            fr = M.DOOR['frames'][M.DOOR['start']]
            g.append(R(rot_r(fr) if turned else fr, fill='#000'))
    else:
        g.append(door_draw(BLUE, False, door_state))
        g.append(door_draw(ORANGE, True, door_state))
        if text:
            for p, s in M.FIXED_LABELS:
                g.append(T(p, s, 12, '#8a877d'))
            g.append(T((768, 380), 'GOLD HALL', 13, '#8a6d00', weight='bold'))
            g.append(T((768, 398), 'gold spawns inside the dashed box', 9.5, '#a08a2a'))
            g.append(T((104, 146), 'BLUE HOME', 16, BLUE, weight='bold'))
            g.append(T((1432, 146), 'ORANGE HOME', 16, ORANGE, weight='bold'))
            g.append(T((256, 400), 'Screen wall', 10, '#555'))
    g.append(R(FLOOR, fill='none', stroke='#1b1b1b', stroke_width=3))
    return '\n'.join(g)


def route_svg(nums):
    g = []

    def line(pts, dash, w=3.4):
        d = ' '.join(f'{x:.0f},{y:.0f}' for x, y in pts)
        return f'<polyline points="{d}" fill="none" stroke="{BLUE}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round" stroke-dasharray="{dash}" opacity="0.85" marker-end="url(#arr)"/>'

    def tag(p, s):
        w = 7.2 * len(s) + 14
        x0 = p[0] - w / 2
        return (f'<rect x="{x0}" y="{p[1]-13}" width="{w}" height="18" rx="3" fill="#fff" stroke="{BLUE}" stroke-width="1"/>'
                + T((x0 + w / 2, p[1]), s, 11, BLUE, weight='bold'))
    g.append(line(nums['paths']['mid'], ''))
    g.append(line(nums['paths']['plaza'], '9 6'))
    g.append(line(nums['paths']['alley'], '2 7'))
    g.append(tag((254, 372), 'Middle route'))
    g.append(tag((270, 742), 'Plaza route'))
    g.append(tag((420, 138), 'Alley route'))
    return '\n'.join(g)


def wall_tags(nums):
    pos = {'b1': (350, 252, 'start'), 'b2': (510, 200, 'start'), 'b3': (322, 440, 'end'), 'b4': (482, 520, 'end'),
           'b5': (256, 300, 'middle'), 'b6': (600, 342, 'middle'), 'b7': (256, 606, 'middle'), 'b9': (540, 606, 'middle'),
           't1': (674, 214, 'start'), 't2': (416, 346, 'middle'), 't3': (636, 436, 'end')}
    g = []
    for k, (x, y, anchor) in pos.items():
        v = nums['walls'][k]
        cut = v >= 0.3
        s = f'-{v:.1f}s' if cut else 'block'
        w = 52 if cut else 44
        x0 = x - w / 2 if anchor == 'middle' else (x if anchor == 'start' else x - w)
        fill, stroke, ink = ('#fff8d6', '#b89b00', '#6b5900') if cut else ('#e9eef5', '#5b7391', '#34495f')
        g.append(f'<rect x="{x0}" y="{y-12}" width="{w}" height="16" rx="8" fill="{fill}" stroke="{stroke}" stroke-width="0.8"/>')
        g.append(T((x0 + w / 2, y), s, 10.5, ink, weight='bold'))
    return '\n'.join(g)


def callouts():
    pts = {1: (700, 612), 2: (222, 448), 3: (556, 232), 4: (366, 404), 5: (470, 754), 6: (838, 530), 7: (706, 160), 8: (626, 366), 9: (312, 216)}
    g = []
    for n, (x, y) in pts.items():
        g.append(f'<circle cx="{x}" cy="{y}" r="10" fill="#111" stroke="#fff" stroke-width="1.5"/>')
        g.append(T((x, y + 4.5), str(n), 12.5, '#fff', weight='bold'))
    return '\n'.join(g)


def door_inset(x0, y0, state):
    s = 1.5
    wx, wy, ww, wh = 580, 480, 168, 136
    g = [f'<g transform="translate({x0},{y0}) scale({s}) translate({-wx},{-wy})">',
         f'<clipPath id="c{state}"><rect x="{wx}" y="{wy}" width="{ww}" height="{wh}"/></clipPath>',
         f'<g clip-path="url(#c{state})">', plan(door_state=state, text=False), '</g>',
         f'<rect x="{wx}" y="{wy}" width="{ww}" height="{wh}" fill="none" stroke="#999" stroke-width="0.8"/>', '</g>']
    return '\n'.join(g), ww * s, wh * s


def html(nums):
    sc = 1.2; mx, my = 60, 104
    W = int(mx * 2 + FW * sc)
    defs = f'''<defs>
<pattern id="brick" width="8" height="8" patternUnits="userSpaceOnUse"><rect width="8" height="8" fill="{BRICKC}"/><path d="M0 4 H8 M4 0 V4 M0 4 V8" stroke="#9a9a9a" stroke-width="0.8"/></pattern>
<pattern id="hatch" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="7" height="7" fill="#e8f7ee"/><line x1="0" y1="0" x2="0" y2="7" stroke="#1f7a4d" stroke-width="2.2"/></pattern>
<marker id="arr" markerWidth="7" markerHeight="7" refX="5" refY="3.5" orient="auto"><path d="M0 0 L7 3.5 L0 7 z" fill="{BLUE}"/></marker>
</defs>'''
    main = f'<g transform="translate({mx},{my}) scale({sc}) translate({-FX},{-FY})">{plan()}{route_svg(nums)}{wall_tags(nums)}{callouts()}</g>'
    py = my + FH * sc + 30
    # legend
    leg = []
    lx, ly = mx, py + 8
    items = [('steel', 'Steel wall / pillar: unbreakable'), ('thick', 'Thick wall: 3 hits (Heavy: 1 hit)'), ('brick', 'Brick wall: 1 hit (not Agile)'),
             ('slit', 'Slit (24 px): only Agile fits'), ('door', 'Corner door + hinge (1 per team)'), ('pit', 'Pit: lose all gold, respawn home'), ('strip', 'Speed strip: faster with arrows'),
             ('low', 'Serving hatch: gold only, no players'),
             ('crate', 'Crate: break for an item'), ('barrel', 'TNT: destroys nearby walls'), ('tag', 'Shortcut wall: time saved if broken'),
             ('tag2', 'Cover wall: blocks shockwaves'), ('slot', 'Change slot: spawns stuff mid-match')]
    for i, (k, t) in enumerate(items):
        yy = ly + i * 31
        if k == 'tag': yy += 0
        if k == 'steel': leg.append(R((lx, yy, 44, 16), fill=STEEL))
        if k == 'thick': leg.append(f'<g transform="translate({lx},{yy-4})">{thick_rect((0, 0, 44, 24))}</g>')
        if k == 'brick': leg.append(brick_rect((lx, yy, 44, 16)))
        if k == 'slit': leg.append(R((lx, yy, 14, 16), fill=THICK) + R((lx + 30, yy, 14, 16), fill=THICK))
        if k == 'door': leg.append(R((lx, yy, 34, 14), fill=BLUE) + f'<circle cx="{lx+40}" cy="{yy+7}" r="7" fill="{ORANGE}" stroke="#fff" stroke-width="1.5"/>')
        if k == 'pit': leg.append(R((lx, yy, 44, 16), fill='#161616'))
        if k == 'strip': leg.append(strip_draw((lx, yy - 2, 52, 20), (-1, 0)))
        if k == 'crate': leg.append(R((lx + 10, yy - 3, 22, 22), fill='#e9e2d3', stroke='#8b7d5c', stroke_width=1))
        if k == 'barrel': leg.append(f'<circle cx="{lx+21}" cy="{yy+8}" r="11" fill="#fff" stroke="#b02a2a" stroke-width="2"/>')
        if k == 'tag': leg.append(f'<rect x="{lx}" y="{yy-1}" width="50" height="18" rx="9" fill="#fff8d6" stroke="#b89b00" stroke-width="0.8"/>' + T((lx + 25, yy + 12), '-1.0s', 11, '#6b5900', weight='bold'))
        if k == 'low': leg.append(low_rect((lx, yy, 44, 16)))
        if k == 'tag2': leg.append(f'<rect x="{lx}" y="{yy-1}" width="50" height="18" rx="9" fill="#e9eef5" stroke="#5b7391" stroke-width="0.8"/>' + T((lx + 25, yy + 12), 'block', 11, '#34495f', weight='bold'))
        if k == 'slot': leg.append(R((lx + 10, yy - 4, 24, 24), fill='#f3ecfb', stroke='#7a4fb5', stroke_width=1.3, stroke_dasharray='5 4', rx=3) + T((lx + 22, yy + 14), '?', 15, '#7a4fb5', weight='bold'))
        leg.append(T((lx + 66, yy + 13), t, 14, '#222', anchor='start'))
    # notes
    nx, ny = mx + 345, py + 8
    notes = [
        ('1', 'Corner door: one door, two doorways (to the middle route and to the plaza). It always blocks one.', 'Hit the door or hinge to swing it. Carry gold out, hit it behind you, the chaser is locked in.'),
        ('2', 'Screen wall: last obstacle before home. Go left or right? The chaser has to guess.', ''),
        ('3', 'Barrel room is a key room: a dead end at the start (Agile can squeeze in). Blow the barrel and', 'the thick wall to the north hall and the brick wall to the vestibule both open.'),
        ('4', 'Middle route: two staggered walls force a snake path (gap 71 px). Each wall is a short steel', 'stub plus a long brick part. Break the brick and the route becomes straight.'),
        ('5', 'Plaza route: speed strip toward your own home. Fastest way back, but it hugs the pit.', ''),
        ('6', 'Steel pillar in the gold hall: players circle it while fighting; it blocks shockwaves.', ''),
        ('7', 'North hall: end of Blue\'s alley, right next to Orange\'s plaza exit. Ambush spot for Blue.', ''),
        ('8', 'Serving hatch (new piece): a low opening in the gold hall wall. Players cannot pass, but', 'you can BANG gold through it to your own side, and hit enemies through it.'),
        ('9', 'Alley partitions are brick: no shortcut, but hitting them sends debris that stuns (0.3 s).', ''),
        ('?', 'Change slots (Overcooked-style): every so often a random slot flashes for 3 s, then grows', 'a brick, crate or TNT barrel, mirrored on both sides. Walls come back, so smashing never ends.'),
    ]
    nt = []
    yy = ny
    for n, a, b in notes:
        nt.append(f'<circle cx="{nx+11}" cy="{yy+9}" r="11" fill="{"#7a4fb5" if n == "?" else "#111"}"/>' + T((nx + 11, yy + 14), n, 14, '#fff', weight='bold'))
        nt.append(T((nx + 32, yy + 14), a, 13.5, '#222', anchor='start'))
        if b:
            nt.append(T((nx + 32, yy + 36), b, 13.5, '#222', anchor='start'))
            yy += 56
        else:
            yy += 34
    tb = []
    tb_end = yy - 94
    # right column: door inset + figure-ground minis
    rx = mx + 1180
    i1, iw, ih = door_inset(rx, py + 36, 'mid')
    i2, _, _ = door_inset(rx + iw + 22, py + 36, 'plaza')
    ins = [T((rx, py + 22), 'How the corner door works', 17, '#000', anchor='start', weight='bold'), i1, i2]
    ins.append(T((rx + iw / 2, py + 36 + ih + 22), 'Start: door blocks the middle route', 14, '#333'))
    ins.append(T((rx + iw + 22 + iw / 2, py + 36 + ih + 22), 'Hit it: swings to block the plaza exit', 14, '#333'))
    fgx, fgy = rx, py + 36 + ih + 56
    fg = [T((fgx, fgy + 14), 'Gets emptier as you smash (black = wall, grey = pit)', 17, '#000', anchor='start', weight='bold')]
    s2 = 0.172
    for i, (m, t) in enumerate((('full', 'Start: many small rooms'), ('skeleton', 'All walls broken: pillars and short walls left'))):
        fg.append(f'<g transform="translate({fgx + i*(FW*s2+18)},{fgy+28}) scale({s2}) translate({-FX},{-FY})">{plan(mode=m, bare=True)}</g>')
        fg.append(T((fgx + i * (FW * s2 + 18) + FW * s2 / 2, fgy + 28 + FH * s2 + 22), t, 13.5, '#333'))
    H = int(max(tb_end + 94, fgy + 28 + FH * s2 + 44, ly + len(items) * 31 + 20))
    body = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="DejaVu Sans, Arial, sans-serif">
{defs}
<rect width="{W}" height="{H}" fill="#ffffff"/>
{T((mx, 46), 'Lobang! Map 1, widescreen proposal v3 (graybox plan, no art)', 30, '#000', anchor='start', weight='bold')}
{T((mx, 80), f'Field 1472x672, 7 columns x 3 rows = 21 rooms, 180-degree rotational symmetry. Blue lines = Blue team\'s three routes. Breakable walls = about {nums["breakable_pct"]}% of wall length. All numbers are starting points.', 16, '#555', anchor='start')}
{main}
{''.join(leg)}
{''.join(nt)}
{''.join(tb)}
{''.join(ins)}
{''.join(fg)}
</svg>'''
    return f'<!DOCTYPE html><html><head><meta charset="utf-8"><style>html,body{{margin:0;background:#fff}}</style></head><body>{body}</body></html>', (W, H)


if __name__ == '__main__':
    nums = json.load(open(sys.argv[1]))
    doc, size = html(nums)
    open(sys.argv[2], 'w', encoding='utf-8').write(doc)
    print(size[0], size[1])
