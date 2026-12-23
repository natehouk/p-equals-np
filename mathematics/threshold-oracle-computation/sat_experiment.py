#!/usr/bin/env python3
"""Empirical companion to "Threshold Idealism".

Experiment A: scaling of an instrumented DPLL solver on random 3-SAT at the
              satisfiability threshold; exponential vs polynomial fit, judged
              on held-out larger sizes.
Experiment B: universal (Levin) search over a three-program family; checks the
              2^(i+3) * t overhead bound proved in ThresholdIdealism.lean.

Pure standard library. Deterministic: every instance has a fixed seed.
Usage: sat_experiment.py OUT.json
"""
import json
import math
import random
import statistics
import sys
import time

RATIO = 4.26  # clauses per variable, near the random 3-SAT threshold


class OutOfFuel(Exception):
    pass


def random_3sat(n, seed):
    rng = random.Random(seed)
    m = round(RATIO * n)
    clauses = []
    for _ in range(m):
        vs = rng.sample(range(1, n + 1), 3)
        clauses.append(tuple(v if rng.random() < 0.5 else -v for v in vs))
    return clauses


def satisfies(clauses, assign):
    """Independent check of a candidate assignment (dict var -> bool)."""
    return all(any(assign.get(abs(l), False) == (l > 0) for l in c) for c in clauses)


# ---------------------------------------------------------------- program 2: DPLL
def simplify(clauses, lit):
    out = []
    neg = -lit
    for c in clauses:
        if lit in c:
            continue
        if neg in c:
            c = tuple(x for x in c if x != neg)
            if not c:
                return None
        out.append(c)
    return out


def dpll(clauses, n, fuel=None):
    """Returns (assignment or None, steps). One step = one literal assignment
    followed by simplification. Raises OutOfFuel when `fuel` steps are used up."""
    steps = 0

    def rec(cls, assign):
        nonlocal steps
        while True:  # unit propagation
            unit = None
            for c in cls:
                if len(c) == 1:
                    unit = c[0]
                    break
            if unit is None:
                break
            steps += 1
            if fuel is not None and steps > fuel:
                raise OutOfFuel
            cls = simplify(cls, unit)
            if cls is None:
                return None
            assign = assign + [unit]
        if not cls:
            return assign
        shortest = min(len(c) for c in cls)
        count = {}
        for c in cls:
            if len(c) == shortest:
                for l in c:
                    count[l] = count.get(l, 0) + 1
        lit = max(sorted(count), key=lambda l: count[l])
        for choice in (lit, -lit):
            steps += 1
            if fuel is not None and steps > fuel:
                raise OutOfFuel
            sub = simplify(cls, choice)
            if sub is not None:
                res = rec(sub, assign + [choice])
                if res is not None:
                    return res
        return None

    res = rec(list(clauses), [])
    if res is None:
        return None, steps
    assign = {v: False for v in range(1, n + 1)}
    for l in res:
        assign[abs(l)] = l > 0
    return assign, steps


# ------------------------------------------------------- program 0: exhaustive search
def brute(clauses, n, fuel=None):
    """One step = one complete assignment evaluated."""
    limit = 2 ** n
    if fuel is not None:
        limit = min(limit, fuel)
    for code in range(limit):
        assign = {v: bool((code >> (v - 1)) & 1) for v in range(1, n + 1)}
        if satisfies(clauses, assign):
            return assign, code + 1
    if limit < 2 ** n:
        raise OutOfFuel
    return None, 2 ** n


# -------------------------------------------------------------- program 1: WalkSAT
def walksat(clauses, n, fuel, seed=12345, noise=0.5):
    """Incomplete local search. One step = one variable flip. Deterministic for a
    fixed seed, and a longer run extends a shorter one, so outputs are monotone in fuel."""
    rng = random.Random(seed)
    assign = {v: rng.random() < 0.5 for v in range(1, n + 1)}
    for step in range(1, fuel + 1):
        unsat = [c for c in clauses if not any(assign[abs(l)] == (l > 0) for l in c)]
        if not unsat:
            return assign, step
        c = rng.choice(unsat)
        if rng.random() < noise:
            v = abs(rng.choice(c))
        else:
            best, best_broken = None, None
            for l in c:
                v2 = abs(l)
                assign[v2] = not assign[v2]
                broken = sum(1 for d in clauses if not any(assign[abs(x)] == (x > 0) for x in d))
                assign[v2] = not assign[v2]
                if best_broken is None or broken < best_broken:
                    best, best_broken = v2, broken
            v = best
        assign[v] = not assign[v]
    raise OutOfFuel


PROGRAMS = [
    ("exhaustive", lambda cls, n, fuel: brute(cls, n, fuel)),
    ("walksat", lambda cls, n, fuel: walksat(cls, n, fuel)),
    ("dpll", lambda cls, n, fuel: dpll(cls, n, fuel)),
]


def total_work(k):
    """Fuel handed out in phases 0..k; equals 2^(k+2) - k - 3 (Lean: totalWork_eq)."""
    return sum(sum(2 ** (j - i) for i in range(j + 1)) for j in range(k + 1))


def usearch(clauses, n, max_phase=40):
    """Phase k runs program i for 2^(k-i) steps, i = 0..min(k, #programs-1).
    Returns (assignment, phase, winning program, fuel allotted to real programs)."""
    allotted = 0
    for k in range(max_phase):
        for i, (_, prog) in enumerate(PROGRAMS):
            if i > k:
                break
            fuel = 2 ** (k - i)
            allotted += fuel
            try:
                out, _ = prog(clauses, n, fuel)
            except OutOfFuel:
                continue
            if out is not None and satisfies(clauses, out):
                return out, k, i, allotted
    return None, None, None, allotted


def linfit(xs, ys):
    n = len(xs)
    mx, my = sum(xs) / n, sum(ys) / n
    sxx = sum((x - mx) ** 2 for x in xs)
    b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sxx
    return my - b * mx, b


def rmse(pred, obs):
    return math.sqrt(sum((p - o) ** 2 for p, o in zip(pred, obs)) / len(obs))


def experiment_a(sizes, per_size, train_max):
    rows = []
    for n in sizes:
        t0 = time.time()
        steps, sat = [], 0
        for j in range(per_size):
            cls = random_3sat(n, 1000 * n + j)
            assign, s = dpll(cls, n)
            if assign is not None:
                assert satisfies(cls, assign), "solver returned an invalid witness"
                sat += 1
            steps.append(s)
        rows.append({
            "n": n, "instances": per_size, "sat_fraction": sat / per_size,
            "median_steps": statistics.median(steps),
            "mean_steps": statistics.fmean(steps),
            "max_steps": max(steps),
            "seconds": round(time.time() - t0, 1),
        })
        print(rows[-1], flush=True)
    train = [r for r in rows if r["n"] <= train_max]
    test = [r for r in rows if r["n"] > train_max]
    fits = {}
    for name, fx in (("exponential", lambda n: n), ("polynomial", math.log)):
        a, b = linfit([fx(r["n"]) for r in train], [math.log(r["median_steps"]) for r in train])
        fits[name] = {
            "intercept": a, "slope": b,
            "train_rmse_log": rmse([a + b * fx(r["n"]) for r in train],
                                   [math.log(r["median_steps"]) for r in train]),
            "heldout_rmse_log": rmse([a + b * fx(r["n"]) for r in test],
                                     [math.log(r["median_steps"]) for r in test]),
            "heldout_predictions": {str(r["n"]): math.exp(a + b * fx(r["n"])) for r in test},
        }
    return {"rows": rows, "train_max": train_max, "fits": fits}


def crosscheck(sizes, per_size):
    """DPLL's answer (SAT and UNSAT alike) against exhaustive search on small inputs."""
    agree = total = unsat = 0
    for n in sizes:
        for j in range(per_size):
            cls = random_3sat(n, 900000 + 1000 * n + j)
            assign, _ = dpll(cls, n)
            ref, _ = brute(cls, n)
            total += 1
            unsat += ref is None
            agree += (ref is None) == (assign is None)
    return {"sizes": sizes, "per_size": per_size, "total": total,
            "unsat": unsat, "agree": agree}


def experiment_b(sizes, per_size, caps):
    runs, violations = [], 0
    for n in sizes:
        found, j = 0, 0
        while found < per_size:
            cls = random_3sat(n, 500000 + 1000 * n + j)
            j += 1
            ref, _ = dpll(cls, n)
            if ref is None:
                continue  # universal search diverges on unsatisfiable inputs
            found += 1
            standalone = []
            for i, (name, prog) in enumerate(PROGRAMS):
                try:
                    out, t = prog(cls, n, caps[name])
                    ok = out is not None and satisfies(cls, out)
                    standalone.append(t if ok else None)
                except OutOfFuel:
                    standalone.append(None)
            out, k, winner, allotted = usearch(cls, n)
            assert out is not None and satisfies(cls, out)
            bounds = [2 ** (i + 3) * t for i, t in enumerate(standalone) if t is not None]
            best_bound = min(bounds)
            if not allotted < best_bound:
                violations += 1
            runs.append({
                "n": n, "standalone_steps": standalone, "phase": k,
                "winner": PROGRAMS[winner][0], "fuel_allotted": allotted,
                "theorem_bound": best_bound, "ratio": allotted / best_bound,
                "model_total_work": total_work(k),
            })
        sub = [r for r in runs if r["n"] == n]
        print({"n": n, "runs": len(sub), "max_ratio": max(r["ratio"] for r in sub),
               "winners": {w: sum(1 for r in sub if r["winner"] == w) for w, _ in PROGRAMS}},
              flush=True)
    return {"runs": runs, "violations": violations}


if __name__ == "__main__":
    out_path = sys.argv[1]
    mode = sys.argv[2] if len(sys.argv) > 2 else "full"
    for k in range(12):
        assert total_work(k) == 2 ** (k + 2) - k - 3
    if mode == "pilot":
        a = experiment_a([20, 40, 60, 80, 100], 6, 60)
        b = experiment_b([20, 30], 3, {"exhaustive": 2 ** 16, "walksat": 20000, "dpll": 10 ** 7})
    else:
        a = experiment_a([20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130, 140], 60, 100)
        b = experiment_b([20, 30, 40, 50], 25,
                         {"exhaustive": 2 ** 14, "walksat": 20000, "dpll": 10 ** 7})
    c = crosscheck([8, 10, 12, 14], 100)
    print(c, flush=True)
    assert c["agree"] == c["total"]
    json.dump({"ratio": RATIO, "experiment_a": a, "experiment_b": b, "crosscheck": c},
              open(out_path, "w"), indent=1)
    print("violations:", b["violations"])
