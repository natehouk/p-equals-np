#!/usr/bin/env python3
"""Turn results.json into results.tex (macros, table rows, plot coordinates)."""
import json, math, sys

r = json.load(open(sys.argv[1]))
A, B, C = r["experiment_a"], r["experiment_b"], r["crosscheck"]
rows, fits, tmax = A["rows"], A["fits"], A["train_max"]
E, P = fits["exponential"], fits["polynomial"]

def sci(x, digits=2):
    e = math.floor(math.log10(abs(x)))
    m = x / 10 ** e
    if -2 <= e <= 3:
        return f"{x:.{max(0, digits - 1 - e)}f}"
    return f"{m:.{digits - 1}f}\\times 10^{{{e}}}"

def num(x):
    return f"{x:,.0f}".replace(",", "\\,")

out = []
def macro(name, val):
    out.append(f"\\newcommand{{\\{name}}}{{{val}}}")

macro("ExpRatio", r["ratio"])
macro("ExpAInstances", rows[0]["instances"])
macro("ExpATrainMax", tmax)
macro("ExpASplit", tmax + 5)
macro("CrossTotal", C["total"]); macro("CrossUnsat", C["unsat"]); macro("CrossAgree", C["agree"])
macro("ExpAExpPref", sci(math.exp(E["intercept"])))
macro("ExpADoubling", f"{math.log(2) / E['slope']:.1f}")
macro("ExpAPolyPref", sci(math.exp(P["intercept"])))
macro("ExpAPolyDeg", f"{P['slope']:.2f}")
macro("ExpAExpTrainRmse", f"{E['train_rmse_log']:.2f}")
macro("ExpAExpTestRmse", f"{E['heldout_rmse_log']:.2f}")
macro("ExpAPolyTrainRmse", f"{P['train_rmse_log']:.2f}")
macro("ExpAPolyTestRmse", f"{P['heldout_rmse_log']:.2f}")
macro("ExpAExpPrefRaw", f"{math.exp(E['intercept']):.10f}")
macro("ExpAExpSlopeRaw", f"{E['slope']:.10f}")
macro("ExpAPolyPrefRaw", f"{math.exp(P['intercept']):.12f}")
macro("ExpAPolyDegRaw", f"{P['slope']:.10f}")

he, hp = E["heldout_rmse_log"], P["heldout_rmse_log"]
better, worse = ("exponential", "polynomial") if he < hp else ("polynomial", "exponential")
lo, hi = min(he, hp), max(he, hp)
under = all(math.exp(P["intercept"] + P["slope"] * math.log(x["n"])) < x["median_steps"]
            for x in rows if x["n"] > tmax)
verdict = (f"On the held-out sizes the {better} model has the smaller error "
           f"({lo:.2f} against {hi:.2f} in natural-log units; a difference of $d$ in these units is a "
           f"factor of $e^{{d}}$ in step count).")
if better == "exponential" and under:
    verdict += (" The polynomial model, extrapolated from the training sizes, underestimates the median "
                "at every held-out size.")
if hi - lo < 0.25:
    verdict += " The two errors are close, and on this evidence alone the models are not clearly separated."
macro("ExpAVerdict", verdict)

trows = []
for x in rows:
    n = x["n"]
    pe = math.exp(E["intercept"] + E["slope"] * n)
    pp = math.exp(P["intercept"] + P["slope"] * math.log(n))
    if n == min(y["n"] for y in rows if y["n"] > tmax):
        trows.append("\\midrule")
    trows.append(f"{n} & {100 * x['sat_fraction']:.0f}\\% & {num(x['median_steps'])} & "
                 f"{num(x['mean_steps'])} & {num(x['max_steps'])} & {num(pe)} & {num(pp)}\\\\")
macro("ExpARows", "\n".join(trows))
macro("ExpACoords", " ".join(f"({x['n']},{x['median_steps']})" for x in rows))

runs = B["runs"]
macro("ExpBRuns", len(runs))
macro("ExpBPerSize", sum(1 for x in runs if x["n"] == runs[0]["n"]))
macro("ExpBViolations", B["violations"])
macro("ExpBMaxRatio", f"{max(x['ratio'] for x in runs):.2f}")
macro("ExpBWinBrute", sum(1 for x in runs if x["winner"] == "exhaustive"))
macro("ExpBWinWalk", sum(1 for x in runs if x["winner"] == "walksat"))
macro("ExpBWinDpll", sum(1 for x in runs if x["winner"] == "dpll"))
open(sys.argv[2], "w").write("\n".join(out) + "\n")
print("\n".join(out))
