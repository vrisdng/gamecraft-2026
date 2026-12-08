# Lobang! map 1, wide-screen redesign (v3, 12-08: less steel, partitions back to brick, serving hatch): layout data and route-time checks.
# Geometry only, no art. All numbers are starting points.
# Field: floor Rect2(32,112,1472,672), homes 144 wide, centre (768,448). Orange = blue turned 180 degrees.
import heapq, math
import numpy as np

FLOOR = (32, 112, 1472, 672)
CENTER = (768, 448)
GX = [176, 336, 496, 656, 880, 1040, 1200, 1360]
GY = [112, 320, 576, 784]
HOME_B = (32, 112, 144, 672)
HOME_O = (1360, 112, 144, 672)
SPAWN_B = (104, 448)


def rot_r(r):
    x, y, w, h = r
    return (2 * CENTER[0] - x - w, 2 * CENTER[1] - y - h, w, h)


def rot_p(p):
    return (2 * CENTER[0] - p[0], 2 * CENTER[1] - p[1])


def V(x, y0, y1, t=24):
    return (x - t / 2, y0, t, y1 - y0)


def H(y, x0, x1, t=24):
    return (x0, y - t / 2, x1 - x0, t)


# ---------------- blue half ----------------
# Skeleton first: STEEL is what is left when every breakable wall is gone. Doorways in steel are offset.
# Breakable walls only sit where they block a short cut, and carry an id so the checks can remove them one at a time.
STEEL = [
    V(176, 112, 178), V(176, 242, 308),      # home wall, row 1: door 64 at y 178..242
    V(176, 332, 416), V(176, 480, 564),      # home wall, row 2: door 64 at y 416..480 (row 3 is open)
    (244, 408, 24, 80),                      # screen wall in the forecourt
    V(336, 332, 390),                        # middle: stub from the north (the brick tip b3 makes it a fin)
    V(496, 506, 564),                        # middle: stub from the south (the brick tip b4 makes it a fin)
    V(336, 588, 644), V(496, 588, 644),      # plaza: two short fins
    H(320, 508, 556),                        # barrel room | vestibule, short stub at the crossing
    H(576, 412, 484),                        # hall | plaza, doorway 64 at the west end
    H(576, 572, 644),                        # vestibule | plaza, east part (keeps the door slam worth it)
    H(576, 716, 868),                        # court south wall
]
THICK = {
    't1': [V(656, 112, 198), V(656, 222, 308)],     # barrel room | north hall, slit 24
    't2': [H(320, 348, 404), H(320, 428, 484)],     # small room | hall, slit 24
    't3': [V(656, 404, 448), V(656, 472, 516)],     # court west wall, slit 24
}
BRICK = {
    'b1': V(336, 176, 308, 16),     # crate room | small room (doorway 64 at the north end)
    'b2': V(496, 112, 244, 16),     # small room | barrel room (doorway 64 at the south end)
    'b3': V(336, 390, 493, 16),     # middle: brick part of the north fin (opening 71 on the south side)
    'b4': V(496, 403, 506, 16),     # middle: brick part of the south fin (opening 71 on the north side)
    'b5': H(320, 188, 324, 16),     # crate room | forecourt
    'b6': H(320, 556, 644, 16),     # barrel room | vestibule
    'b7': H(576, 188, 324, 16),     # forecourt | plaza
    'b9': H(576, 508, 572, 16),     # vestibule | plaza, west part
}
LOW = [V(656, 332, 404)]            # serving hatch in the court west wall: people cannot pass, gold and shockwaves can
CRATES = [(232, 232, 28, 28), (268, 248, 28, 28)]
BARRELS = [(600, 262)]
PITS = [(380, 724, 420, 60)]
STRIPS = [((360, 696, 440, 28), (-1, 0))]
DOOR = {'hinge': (656, 576), 'frames': {'mid': (648, 516, 16, 48), 'plaza': (668, 568, 48, 16)}, 'start': 'mid'}
LABELS = [((256, 136), 'Crate room'), ((416, 290), 'Small room'), ((566, 136), 'Barrel room'), ((300, 548), 'Forecourt'),
          ((416, 540), 'Hall'), ((592, 392), 'Vestibule'), ((256, 668), 'Plaza')]
FIXED_STEEL = [(744, 424, 48, 48)]          # block in the middle of the court
COURT = (668, 332, 200, 232)
SPAWN_ZONE = (692, 356, 152, 184)
FIXED_LABELS = [((832, 292), 'North hall'), ((836, 748), 'South hall')]
# change slots: mid-match, one slot and its turned twin get a random piece (brick block, crate or barrel) after a warning
SLOTS = [(416, 204), (416, 474), (432, 646)]
FIXED_SLOTS = [(768, 236), (768, 660)]
PILLARS = [(x - 12, y - 12, 24, 24) for x in GX for y in (320, 576)]

# ---------------- characters (graybox numbers) ----------------
CHARS = {
    # carry speed for 1, 2, 3 pieces = carry_speed * carry_factor ** (pieces - 1), as in gameplay/player.gd
    'Agile': {'r': 9, 'v': 235.0, 'carry': [142 * 0.7 ** n for n in (0, 1, 2)]},
    'Mid': {'r': 14, 'v': 215.0, 'carry': [142 * 0.8 ** n for n in (0, 1, 2)]},
    'Heavy': {'r': 19, 'v': 185.0, 'carry': [124 * 0.9 ** n for n in (0, 1, 2)]},
}
KNOCK = 0.15    # measured in the graybox 12-08: a tap BANG on the run costs the balanced character about 0.15 s at a brick wall (0.22 if late).
                # The corner door is not built yet; its knock is assumed to cost the same. (Was a guessed 0.4.)
RAM_GAIN = 0.12 # measured: the heavy character's lunge through a brick wall is about 0.12 s faster than walking; its tap on a thick wall costs nothing

# ---------------- grid path finder ----------------
CELL = 4
NX = FLOOR[2] // CELL
NY = FLOOR[3] // CELL
XX, YY = np.meshgrid(FLOOR[0] + CELL / 2 + CELL * np.arange(NX), FLOOR[1] + CELL / 2 + CELL * np.arange(NY))


def _neighbours():
    out = []
    for di in (-2, -1, 0, 1, 2):
        for dj in (-2, -1, 0, 1, 2):
            if (di, dj) == (0, 0) or (abs(di) == 2 and abs(dj) == 2) or (abs(di) == 2 and dj == 0) or (di == 0 and abs(dj) == 2):
                continue
            checks = []
            if abs(di) + abs(dj) == 2 and abs(di) == 1:
                checks = [(di, 0), (0, dj)]
            if abs(di) + abs(dj) == 3:
                sx, sy = (1 if di > 0 else -1), (1 if dj > 0 else -1)
                checks = [(sx, 0), (sx, sy)] if abs(di) == 2 else [(0, sy), (sx, sy)]
            d = math.hypot(di, dj) * CELL
            out.append((di, dj, d, checks, di / math.hypot(di, dj), dj / math.hypot(di, dj)))
    return out


NB = _neighbours()


def obstacles(removed=(), doors=('mid', 'mid'), skeleton=False):
    """Solid rects for one state. doors = (blue panel position, orange panel position)."""
    rects = []
    for turned in (False, True):
        t = rot_r if turned else (lambda r: r)
        pre = 'o' if turned else ''
        rects += [t(r) for r in STEEL] + [t(r) for r in LOW]
        if not skeleton:
            for k, rs in THICK.items():
                if pre + k not in removed:
                    rects += [t(r) for r in rs]
            for k, r in BRICK.items():
                if pre + k not in removed:
                    rects.append(t(r))
            if pre + 'crates' not in removed:
                rects += [t(r) for r in CRATES]
        rects.append(t(DOOR['frames'][doors[1 if turned else 0]]))
    return rects + PILLARS + FIXED_STEEL


_mask_cache = {}


def mask(radius, removed=(), doors=('mid', 'mid'), skeleton=False):
    key = (radius, frozenset(removed), doors, skeleton)
    if key in _mask_cache:
        return _mask_cache[key]
    free = (XX >= FLOOR[0] + radius) & (XX <= FLOOR[0] + FLOOR[2] - radius) & (YY >= FLOOR[1] + radius) & (YY <= FLOOR[1] + FLOOR[3] - radius)
    for x, y, w, h in obstacles(removed, doors, skeleton):
        dx = np.maximum(np.maximum(x - XX, XX - (x + w)), 0)
        dy = np.maximum(np.maximum(y - YY, YY - (y + h)), 0)
        free &= (dx * dx + dy * dy) >= radius * radius
    for p in PITS + [rot_r(p) for p in PITS]:
        x, y, w, h = p
        free &= ~((XX > x - 6) & (XX < x + w + 6) & (YY > y - 6) & (YY < y + h + 6))
    strip = np.zeros(XX.shape, dtype=np.int8)
    for (r, d) in STRIPS:
        x, y, w, h = r
        strip[(XX >= x) & (XX <= x + w) & (YY >= y) & (YY <= y + h)] = 1
        x, y, w, h = rot_r(r)
        strip[(XX >= x) & (XX <= x + w) & (YY >= y) & (YY <= y + h)] = 2
    out = (free.tolist(), strip.tolist())
    _mask_cache[key] = out
    return out


def cell_of(p):
    return (int((p[0] - FLOOR[0]) // CELL), int((p[1] - FLOOR[1]) // CELL))


def pos_of(c):
    return (FLOOR[0] + CELL / 2 + CELL * c[0], FLOOR[1] + CELL / 2 + CELL * c[1])


def nearest_free(free, c):
    if free[c[1]][c[0]]:
        return c
    for rad in range(1, 12):
        for dj in range(-rad, rad + 1):
            for di in range(-rad, rad + 1):
                i, j = c[0] + di, c[1] + dj
                if 0 <= i < NX and 0 <= j < NY and free[j][i]:
                    return (i, j)
    raise ValueError('no free cell near %s' % (c,))


def dijkstra(src, radius, removed=(), doors=('mid', 'mid'), skeleton=False, strips=True, goal=None):
    """Effective distance (px at normal speed) from the source point(s) to every cell.
    goal: optional function(i, j) -> bool to stop early. Returns (dist, prev, hit)."""
    free, strip = mask(radius, removed, doors, skeleton)
    INF = 1e18
    dist = [[INF] * NX for _ in range(NY)]
    prev = {}
    heap = []
    for p in (src if isinstance(src, list) else [src]):
        c = nearest_free(free, cell_of(p))
        dist[c[1]][c[0]] = 0.0
        heap.append((0.0, c[0], c[1]))
    heapq.heapify(heap)
    hit = None
    while heap:
        d, i, j = heapq.heappop(heap)
        if d > dist[j][i]:
            continue
        if goal and goal(i, j):
            hit = (i, j)
            break
        s = strip[j][i] if strips else 0
        for di, dj, cost, checks, ux, uy in NB:
            a, b = i + di, j + dj
            if not (0 <= a < NX and 0 <= b < NY) or not free[b][a]:
                continue
            ok = True
            for ci, cj in checks:
                if not free[j + cj][i + ci]:
                    ok = False
                    break
            if not ok:
                continue
            c2 = cost
            if s == 1 and ux < -0.5 or s == 2 and ux > 0.5:
                c2 = cost / 1.5
            nd = d + c2
            if nd < dist[b][a]:
                dist[b][a] = nd
                prev[(a, b)] = (i, j)
                heapq.heappush(heap, (nd, a, b))
    return dist, prev, hit


def path_to(prev, c):
    pts = [pos_of(c)]
    while c in prev:
        c = prev[c]
        pts.append(pos_of(c))
    return pts[::-1]


def simplify(pts, eps=5.0):
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    L = math.dist(a, b) or 1e-9
    best, idx = 0.0, 0
    for k in range(1, len(pts) - 1):
        p = pts[k]
        d = abs((b[0] - a[0]) * (a[1] - p[1]) - (a[0] - p[0]) * (b[1] - a[1])) / L
        if d > best:
            best, idx = d, k
    if best <= eps:
        return [a, b]
    return simplify(pts[:idx + 1], eps)[:-1] + simplify(pts[idx:], eps)


def trip(a, b, radius, **kw):
    """Effective px and the path from point a to point b (b may be a goal function)."""
    if callable(b):
        dist, prev, hit = dijkstra(a, radius, goal=b, **kw)
        if hit is None:
            return math.inf, []
        return dist[hit[1]][hit[0]], path_to(prev, hit)
    free, _ = mask(radius, kw.get('removed', ()), kw.get('doors', ('mid', 'mid')), kw.get('skeleton', False))
    c = nearest_free(free, cell_of(b))
    dist, prev, hit = dijkstra(a, radius, goal=lambda i, j: (i, j) == c, **kw)
    if hit is None:
        return math.inf, []
    return dist[c[1]][c[0]], path_to(prev, c)


in_home_b = lambda i, j: FLOOR[0] + CELL / 2 + CELL * i <= 158
# gold reference points: the four sides of the court block
RING = [(768, 392), (768, 504), (716, 448), (820, 448)]


def to_court(radius, **kw):
    """Average effective px from the blue spawn to the four ring points, and the path to the nearest."""
    dist, prev, _ = dijkstra(SPAWN_B, radius, **kw)
    free, _ = mask(radius, kw.get('removed', ()), kw.get('doors', ('mid', 'mid')), kw.get('skeleton', False))
    cs = [nearest_free(free, cell_of(p)) for p in RING]
    ds = [dist[c[1]][c[0]] for c in cs]
    k = min(range(4), key=lambda n: ds[n])
    return sum(ds) / 4, path_to(prev, cs[k])


def from_court(radius, **kw):
    """Average effective px from the four ring points to the blue home, and the path from the west point."""
    tot = 0
    for p in RING:
        d, _ = trip(p, in_home_b, radius, **kw)
        tot += d
    d, path = trip(RING[2], in_home_b, radius, **kw)
    return tot / 4, path


def wall_shares():
    """Length of steel, breakable and hatch walls inside one half (pillars and the home wall left out)."""
    L = lambda r: max(r[2], r[3])
    steel = sum(L(r) for r in STEEL[4:])
    brick = sum(L(r) for r in BRICK.values())
    thick = sum(L(r) for rs in THICK.values() for r in rs)
    low = sum(L(r) for r in LOW)
    return {'steel': steel, 'brick': brick, 'thick': thick, 'low': low}
