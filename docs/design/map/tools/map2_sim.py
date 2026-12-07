# Lobang! map 1 (v3): where each of the three characters is, second by second, on the way to the gold and back home with one piece.
import json, math, sys
import map2_layout as M
from map2_layout import trip, mask, cell_of, in_home_b, SPAWN_B, CHARS, KNOCK, RAM_GAIN
import map2_draw as D

GOLD = (716, 448)       # one fixed gold spot, just west of the court block, so the three runs compare


def timeline(path, radius, speed, kw, t0=0.0):
    """Seconds at every point of a dense path (strip boost included)."""
    free, strip = mask(radius, kw.get('removed', ()), kw.get('doors', ('mid', 'mid')), False)
    t = [t0]
    for a, b in zip(path, path[1:]):
        d = math.dist(a, b)
        i, j = cell_of(a)
        if strip[j][i] == 1 and (b[0] - a[0]) / d < -0.5:
            d /= 1.5
        t.append(t[-1] + d / speed)
    return t


def marks(path, t):
    """Points where each whole second falls."""
    out = []
    n = 1
    for k in range(1, len(path)):
        while t[k] >= n:
            f = (n - t[k - 1]) / (t[k] - t[k - 1]) if t[k] > t[k - 1] else 0
            out.append((n, (path[k - 1][0] + f * (path[k][0] - path[k - 1][0]), path[k - 1][1] + f * (path[k][1] - path[k - 1][1]))))
            n += 1
    return out


RUNS = [
    {'name': 'Agile', 'go_kw': {'doors': ('mid', 'mid')}, 'back_kw': {'doors': ('mid', 'mid')}, 'pause': None, 'removed': (), 'door': 'mid'},
    {'name': 'Mid', 'go_kw': {'doors': ('plaza', 'mid')}, 'back_kw': {'doors': ('plaza', 'mid')}, 'pause': ((640, 540), 'knock door', KNOCK), 'removed': (), 'door': 'plaza'},
    {'name': 'Heavy', 'go_kw': {'doors': ('mid', 'mid'), 'removed': ('b3', 't3')}, 'back_kw': {'doors': ('mid', 'mid'), 'removed': ('b3', 't3')},
     'pause': ((322, 452), 'ram brick', -RAM_GAIN), 'removed': ('b3', 't3'), 'door': 'mid'},
]
out = []
for run in RUNS:
    c = CHARS[run['name']]
    r, v, vc = c['r'], c['v'], c['carry'][0]
    d, go = trip(SPAWN_B, GOLD, r, **run['go_kw'])
    tg = timeline(go, r, v, run['go_kw'])
    if run['pause']:
        # the knock or the wall hit costs KNOCK seconds at the point of the path nearest to it
        px, py = run['pause'][0]
        cost = run['pause'][2]
        k = min(range(len(go)), key=lambda n: math.dist(go[n], (px, py)))
        tg = [x + (cost if n >= k else 0) for n, x in enumerate(tg)]
        for n in range(1, len(tg)):
            tg[n] = max(tg[n], tg[n - 1])
        run['pause_at'] = go[k]
    d2, back = trip(GOLD, in_home_b, r, **run['back_kw'])
    tb = timeline(back, r, vc, run['back_kw'])
    # the same way home for an empty-handed chaser of the same kind
    tc = timeline(back, r, v, run['back_kw'])
    out.append({'name': run['name'], 'go': go, 'go_t': round(tg[-1], 1), 'go_marks': marks(go, tg), 'back': back, 'back_t': round(tb[-1], 1),
                'back_marks': marks(back, tb), 'chase_t': round(tc[-1], 1), 'removed': run['removed'], 'door': run['door'],
                'pause': (run.get('pause_at'), run['pause'][1]) if run['pause'] else None, 'r': r, 'v': v, 'vc': vc})
    print(run['name'], 'go', out[-1]['go_t'], 'back', out[-1]['back_t'], 'chaser same way', out[-1]['chase_t'])
json.dump(out, open(sys.argv[1], 'w'), ensure_ascii=False)
