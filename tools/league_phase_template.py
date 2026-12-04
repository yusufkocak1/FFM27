# Generates packages/ffm_core/lib/src/europe/league_phase_templates.dart:
# python3 tools/league_phase_template.py packages/ffm_core/lib/src/europe/league_phase_templates.dart
import random, sys, time
sys.setrecursionlimit(10000)

def structure(pots, size, two, rng):
    teams = [(p, k) for p in range(pots) for k in range(size)]
    def perm_ok(perm, derange):
        return all(perm[i] != i for i in range(size)) if derange else True
    edges = []
    opp = {t: set() for t in teams}
    def add(h, a):
        assert a not in opp[h]
        opp[h].add(a); opp[a].add(h); edges.append((h, a))
    while True:
        edges.clear(); [s.clear() for s in opp.values()]
        ok = True
        try:
            for i in range(pots):
                for j in range(i, pots):
                    if two:
                        if i == j:
                            order = list(range(size)); rng.shuffle(order)
                            for k in range(size): add((i, order[k]), (i, order[(k + 1) % size]))
                        else:
                            a = list(range(size)); rng.shuffle(a)
                            b = list(range(size)); rng.shuffle(b)
                            for k in range(size):
                                add((i, a[k]), (j, b[k]))
                                add((j, b[k]), (i, a[(k + 1) % size]))
                    else:
                        if i == j:
                            perm = list(range(size)); rng.shuffle(perm)
                            for x in range(0, size, 2): add((i, perm[x]), (i, perm[x+1]))
                        else:
                            perm = list(range(size)); rng.shuffle(perm)
                            for x in range(size): add((i, x), (j, perm[x]))
        except (ValueError, AssertionError):
            continue
        return teams, edges

def orient(teams, edges, rng):
    # Euler orientation for even-degree graph
    adj = {t: [] for t in teams}
    for idx, (a, b) in enumerate(edges):
        adj[a].append(idx); adj[b].append(idx)
    for t in adj: rng.shuffle(adj[t])
    used = [False]*len(edges); out = [None]*len(edges)
    for s in teams:
        stack = [s]
        while stack:
            v = stack[-1]
            while adj[v] and used[adj[v][-1]]: adj[v].pop()
            if not adj[v]: stack.pop(); continue
            e = adj[v].pop(); used[e] = True
            a, b = edges[e]; o = b if a == v else a
            out[e] = (v, o); stack.append(o)
    return out

def colour(teams, edges, mds, rng, budget):
    inc = {t: [] for t in teams}
    for i, (h, a) in enumerate(edges): inc[h].append(i); inc[a].append(i)
    col = [None]*len(edges)
    venue = {t: [None]*mds for t in teams}
    steps = [0]
    def options(e):
        h, a = edges[e]
        res = []
        for c in range(mds):
            if venue[h][c] is not None or venue[a][c] is not None: continue
            if streak(h, c, True) or streak(a, c, False): continue
            res.append(c)
        return res
    def streak(t, c, home):
        v = venue[t]
        def val(i): return v[i] if 0 <= i < mds else None
        for start in (c-2, c-1, c):
            seq = [home if i == c else val(i) for i in range(start, start+3)]
            if all(x == home for x in seq) and start >= 0 and start+2 < mds: return True
        return False
    def solve(remaining):
        steps[0] += 1
        if steps[0] > budget: return False
        if not remaining: return True
        best, bopts = None, None
        for e in remaining:
            o = options(e)
            if bopts is None or len(o) < len(bopts):
                best, bopts = e, o
                if not o: return False
        rng.shuffle(bopts)
        remaining.remove(best)
        h, a = edges[best]
        for c in bopts:
            col[best] = c; venue[h][c] = True; venue[a][c] = False
            if solve(remaining): return True
            venue[h][c] = None; venue[a][c] = None
        remaining.add(best)
        col[best] = None
        return False
    return col if solve(set(range(len(edges)))) else None

def make(pots, two, mds, seed):
    rng = random.Random(seed)
    size = 36 // pots
    for attempt in range(1000):
        teams, edges = structure(pots, size, two, rng)
        if not two: edges = orient(teams, edges, rng)
        t0 = time.time()
        col = colour(teams, edges, mds, rng, 20000)
        if col:
            print(f"pots={pots} attempt={attempt} {time.time()-t0:.2f}s", file=sys.stderr)
            return sorted((h[0], h[1], a[0], a[1], c+1) for (h, a), c in zip(edges, col))
    raise SystemExit("failed")

TWO_PER_POT_TEMPLATES = 24
ONE_PER_POT_TEMPLATES = 8

def _job(args):
    return make(*args)


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool() as pool:
        two = pool.map(_job, [(4, True, 8, 100 + i) for i in range(TWO_PER_POT_TEMPLATES)], chunksize=1)
        one = pool.map(_job, [(6, False, 6, 200 + i) for i in range(ONE_PER_POT_TEMPLATES)], chunksize=1)
    with open(sys.argv[1], "w") as f:
        f.write("// Generated by tools/league_phase_template.py. Each entry: (homePot, homeSlot, awayPot, awaySlot, matchday).\n")
        for name, templates in (("twoPerPotTemplates", two), ("onePerPotTemplates", one)):
            f.write(f"const {name} = <List<(int, int, int, int, int)>>[\n")
            for rows in templates:
                f.write("  [\n")
                for i in range(0, len(rows), 8):
                    f.write("    " + " ".join(f"({r[0]}, {r[1]}, {r[2]}, {r[3]}, {r[4]})," for r in rows[i:i + 8]) + "\n")
                f.write("  ],\n")
            f.write("];\n\n")
