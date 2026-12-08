"""Build report charts from outputs/*.csv. Run after build.sh.

All charts share one house style: Arial (Liberation Sans) type, black ink,
neutral greys and a light grid. Two highlight colors carry meaning, never team
identity: blue marks the key finding, orange marks an exception or warning. Figure titles and source notes live in the
report, not inside the images.
"""
import csv
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager

INK, MUTED, GRID, LIGHT, MID = "#000000", "#555555", "#e3e3e3", "#c4c4c4", "#8a8a8a"
BLUE, ORANGE = "#1f5fae", "#d9661f"  # key finding, exception/warning
RED = INK
PAPER = "#ffffff"

names = {f.name for f in font_manager.fontManager.ttflist}
fam = next((n for n in ("Arial", "Liberation Sans", "Helvetica") if n in names), "DejaVu Sans")
plt.rcParams.update({
    "font.family": fam, "font.size": 11, "text.color": INK,
    "axes.edgecolor": LIGHT, "axes.labelcolor": MUTED, "axes.labelsize": 10.5,
    "axes.spines.top": False, "axes.spines.right": False, "axes.spines.left": False,
    "axes.grid": True, "axes.grid.axis": "y", "grid.color": GRID, "grid.linewidth": .8,
    "axes.axisbelow": True, "xtick.color": MUTED, "ytick.color": MUTED,
    "xtick.labelsize": 10, "ytick.labelsize": 10, "ytick.left": False,
    "figure.facecolor": PAPER, "axes.facecolor": PAPER, "savefig.facecolor": PAPER,
    "svg.fonttype": "path", "svg.hashsalt": "mlb-payroll",
})


def rows(p):
    return list(csv.DictReader(open(p)))


def save(fig, name):
    fig.savefig(f"docs/img/{name}.svg", bbox_inches="tight", pad_inches=.08, metadata={"Date": None})
    fig.savefig(f"docs/img/{name}.png", dpi=200, bbox_inches="tight", pad_inches=.08)
    plt.close(fig)


def short_years(ax, yrs):
    ax.set_xticks(yrs)
    ax.set_xticklabels([f"'{str(y)[2:]}" if y not in (yrs[0], yrs[-1]) else str(y) for y in yrs])


# Figure 1 (lead): titles and postseason rate by payroll quartile, 2006-2026 excl. 2020
q = rows("outputs/21_long_run_quartiles.csv")
labels = ["Top quartile", "Second", "Third", "Bottom quartile"]
titles = [int(x["titles"]) for x in q]
post = [float(x["postseason_rate_pct"]) for x in q]
fig, (a1, a2) = plt.subplots(1, 2, figsize=(6.6, 3.4), gridspec_kw={"wspace": .35})
for ax, vals, fmt, ttl in [(a1, titles, "{:.0f}", "World Series titles"), (a2, post, "{:.0f}%", "Made the postseason")]:
    ax.barh(range(4), vals, color=[BLUE, LIGHT, LIGHT, LIGHT], height=.62)
    ax.invert_yaxis()
    ax.set_yticks(range(4)); ax.set_yticklabels(labels if ax is a1 else [""] * 4, color=INK, fontsize=10.5)
    ax.grid(False); ax.spines["bottom"].set_visible(False); ax.set_xticks([])
    for i, v in enumerate(vals):
        ax.text(v + max(vals) * .03, i, fmt.format(v), va="center", fontsize=12, color=BLUE if i == 0 else INK, weight="bold")
    ax.set_xlim(0, max(vals) * 1.22)
    ax.set_title(ttl, loc="left", fontsize=11, color=MUTED, pad=10)
save(fig, "quartile_outcomes")

# Figure 2: payroll-wins correlation by season with 95% CI
src = rows("outputs/12_long_run_payroll_vs_wins.csv")
r = [x for x in src if x["sample"].startswith("Season ")]
yrs = [int(x["sample"].split()[1]) for x in r]
rv = [float(x["r_win_pct"]) for x in r]
lo = [float(x["r_win_ci_low"]) for x in r]; hi = [float(x["r_win_ci_high"]) for x in r]
pooled = [float(x["r_win_pct"]) for x in src if x["sample"].startswith("Pooled 2006-2026 excluding")][0]
fig, ax = plt.subplots(figsize=(9.6, 4.2))
ax.axhline(0, color=MID, lw=1)
ax.axhline(pooled, color=BLUE, ls=(0, (4, 3)), lw=1.3)
for y, v, a, b in zip(yrs, rv, lo, hi):
    ax.plot([y, y], [a, b], color=LIGHT, lw=3, solid_capstyle="round")
    if y == 2020:
        ax.plot(y, v, "o", ms=7.5, mfc=PAPER, mec=ORANGE, mew=2)
    else:
        ax.plot(y, v, "o", ms=7, color=INK)
ax.text(2026.9, pooled, f"Pooled r = {pooled:.2f}", va="center", fontsize=10, color=BLUE, weight="bold")
ax.text(2020, lo[yrs.index(2020)] - .05, "2020\n60 games", ha="center", va="top", fontsize=9.5, color=ORANGE, weight="bold")
short_years(ax, yrs); ax.set_xlim(2005.4, 2026.6)
ax.set_ylim(-.42, .9); ax.set_ylabel("Correlation (r), payroll vs win %")
save(fig, "long_run_correlation")

# Figure 3: parity vs payroll spread, small multiples
b = rows("outputs/03_competitive_balance_by_season.csv")
yrs = [int(x["season"]) for x in b]
ns = [float(x["noll_scully"]) for x in b]; ratio = [float(x["top_to_bottom_payroll_ratio"]) for x in b]
champ = [x["champion"] for x in b]
fig, (a1, a2) = plt.subplots(1, 2, figsize=(9.6, 3.8), gridspec_kw={"wspace": .28})
a1.plot(yrs, ns, "-o", color=BLUE, lw=2.2, ms=6)
for y, v, c in zip(yrs, ns, champ):
    a1.text(y, v + .045, c, ha="center", fontsize=9, color=MUTED)
a1.set_ylim(1.5, 2.45); a1.set_title("On-field spread (Noll-Scully, lower = more parity)", loc="left", fontsize=10.5, color=MUTED)
a2.plot(yrs, ratio, "-o", color=ORANGE, lw=2.2, ms=6)
a2.set_ylim(3.8, 5.4); a2.set_title("Highest / lowest payroll", loc="left", fontsize=10.5, color=MUTED)
a2.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:.1f}x"))
for ax in (a1, a2):
    ax.set_xticks(yrs); ax.set_xticklabels([str(y) for y in yrs], fontsize=9.5)
save(fig, "balance_vs_payroll_spread")

# Figure 4: 2026 CBT payroll by club against the proposed floor and cap
f = sorted(rows("outputs/05_floor_cap_exposure_2026.csv"), key=lambda x: float(x["cbt_payroll_2026_m"]))
teams = [x["team"] for x in f]; pay = [float(x["cbt_payroll_2026_m"]) for x in f]
FLOOR, CAP = 180.2, 258.2
fig, ax = plt.subplots(figsize=(9.6, 7.6))
ax.grid(axis="x", color=GRID); ax.grid(axis="y", visible=False)
ax.axvspan(FLOOR, CAP, color="#f2f2f2", zorder=0)
cols = [ORANGE if p < FLOOR else (BLUE if p > CAP else LIGHT) for p in pay]
ax.barh(range(len(teams)), pay, color=cols, height=.68, zorder=2)
for i, (t, p) in enumerate(zip(teams, pay)):
    ax.text(p + 4, i, f"${p:.0f}M", va="center", fontsize=8.8, color=MUTED, zorder=3)
ax.set_yticks(range(len(teams)))
ax.set_yticklabels(teams, fontsize=9)
for x, s, ha in [(FLOOR, "Proposed floor \\$180.2M ", "right"), (CAP, " Proposed cap \\$258.2M", "left")]:
    ax.axvline(x, color=INK, lw=1, zorder=3)
    ax.text(x, len(teams) - .1, s, ha=ha, va="bottom", fontsize=9.5, color=INK)
ax.set_xlim(0, 470); ax.set_ylim(-.7, len(teams) + .6)
ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"${v:.0f}M"))
ax.spines["bottom"].set_visible(False); ax.tick_params(axis="x", length=0)
save(fig, "floor_cap_by_club")

# Figure 5: spending concentration, top-5 share of league opening-day payroll
c = rows("outputs/16_spending_concentration.csv")
yrs = [int(x["season"]) for x in c]; t5 = [float(x["top5_share_pct"]) for x in c]
fig, ax = plt.subplots(figsize=(9.6, 4))
bars = ax.bar(yrs, t5, color=[BLUE if y == 2026 else LIGHT for y in yrs], width=.7)
bars[yrs.index(2020)].set_hatch("////"); bars[yrs.index(2020)].set_facecolor(PAPER); bars[yrs.index(2020)].set_edgecolor(ORANGE)
ax.axhline(100 * 5 / 30, color=INK, ls=(0, (4, 3)), lw=1)
ax.text(2026.7, 100 * 5 / 30, "Equal split\n16.7%", va="center", fontsize=9.5, color=INK)
for y, v in zip(yrs, t5):
    if y in (2018, 2026):
        ax.text(y, v + .5, f"{v:.1f}%", ha="center", fontsize=10, color=BLUE if y == 2026 else INK, weight="bold")
ax.set_ylim(0, 33); short_years(ax, yrs); ax.set_xlim(2005.3, 2026.7)
ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:.0f}%"))
ax.set_ylabel("Top five clubs' share of payroll")
save(fig, "spending_concentration")

# Figure 6: Cardinals payroll index 2006-2026
s = rows("outputs/20_cardinals_long_run.csv")
yrs = [int(x["season"]) for x in s]; idx = [float(x["payroll_index"]) for x in s]
fig, ax = plt.subplots(figsize=(9.6, 4))
ax.axhline(1, color=INK, ls=(0, (4, 3)), lw=1)
ax.text(2026.7, 1, "League\naverage", va="center", fontsize=9.5, color=INK)
ax.fill_between(yrs, idx, 1, where=[v < 1 for v in idx], color=ORANGE, alpha=.16, interpolate=True, lw=0)
ax.plot(yrs, idx, "-", color=BLUE, lw=2.2)
for y, v in zip(yrs, idx):
    ax.plot(y, v, "o", ms=5.5, mfc=PAPER if y == 2020 else BLUE, mec=BLUE, mew=1.5)
ax.text(2026, idx[-1] - .07, f"{idx[-1]:.2f}x", ha="center", va="top", fontsize=11, color=ORANGE, weight="bold")
ax.set_ylim(.4, 1.4); short_years(ax, yrs); ax.set_xlim(2005.3, 2026.7)
ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:.1f}x"))
ax.set_ylabel("Opening-day payroll vs league average")
save(fig, "cardinals_payroll_index")

# Figure 7: policy scenarios, top-to-bottom payroll ratio
p = [x for x in rows("outputs/18_policy_scenarios.csv") if x["top_to_bottom_ratio"] and not x["scenario"].startswith("F.")]
names = {"A": "Status quo (2026)", "B": "MLB proposal: cap + floor", "C": "Floor only, $180.2M",
         "D": "Floor at 50% of revenue", "G": "Players' floor, $150M"}
p = sorted(p, key=lambda x: -float(x["top_to_bottom_ratio"]))
lab = [names[x["scenario"][0]] for x in p]; val = [float(x["top_to_bottom_ratio"]) for x in p]
added = [float(x["added_spending_m"]) for x in p]; removed = [float(x["removed_spending_m"]) for x in p]
fig, ax = plt.subplots(figsize=(9.6, 3.6))
ax.grid(axis="x", color=GRID); ax.grid(axis="y", visible=False)
ax.barh(range(len(p)), val, color=[BLUE if "Floor only" in l else LIGHT for l in lab], height=.62)
ax.invert_yaxis(); ax.set_yticks(range(len(p))); ax.set_yticklabels(lab, color=INK, fontsize=10.5)
for i, (v, a_, r_) in enumerate(zip(val, added, removed)):
    note = f"{v:.2f}x"
    if a_ or r_:
        note += f"   +\\${a_:.0f}M added" + (f", \u2212\\${r_:.0f}M removed" if r_ else ", none removed")
    ax.text(v + .08, i, note, va="center", fontsize=10, color=BLUE if "Floor only" in lab[i] else MUTED, weight="bold" if "Floor only" in lab[i] else "normal")
ax.set_xlim(0, 9.2); ax.spines["bottom"].set_visible(False); ax.tick_params(axis="x", length=0)
ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v:.0f}x"))
ax.set_xlabel("Highest / lowest club payroll")
save(fig, "policy_scenarios")

# Contract length: pay in years 1-5 vs after year 5, with bWAR in each part
k = [x for x in rows("outputs/22_contract_length_limit.csv") if int(x["seasons_after_5_through_2026"]) > 0]
nm = [f'{x["player"]} ({x["contract_years"]} yrs)' for x in k]
p15 = [float(x["pay_years_1_5_m"]) for x in k]; pa5 = [float(x["pay_after_5_m"]) for x in k]
w15 = [float(x["bwar_years_1_5"]) for x in k]; wa5 = [float(x["bwar_after_5"]) for x in k]
fig, ax = plt.subplots(figsize=(9.6, 3.6))
ax.grid(axis="x", color=GRID); ax.grid(axis="y", visible=False)
good = [w > 0 for w in wa5]
ax.barh(range(len(k)), p15, color=LIGHT, height=.62, label="Pay, years 1-5")
ax.barh(range(len(k)), pa5, left=p15, color=[BLUE if g else ORANGE for g in good], height=.62)
ax.invert_yaxis(); ax.set_yticks(range(len(k))); ax.set_yticklabels(nm, color=INK, fontsize=10.5)
for i in range(len(k)):
    ax.text(p15[i] / 2, i, f"{w15[i]:+.1f} bWAR".replace("+0.0", "0.0").replace("-", "\u2212"), va="center", ha="center", fontsize=9.5, color=INK)
    ax.text(p15[i] + pa5[i] + 4, i, f"\\${pa5[i]:.0f}M for {wa5[i]:+.1f} bWAR".replace("+0.0", "0.0").replace("-", "\u2212"),
            va="center", fontsize=10, weight="bold", color=BLUE if good[i] else ORANGE)
ax.set_xlim(0, 330); ax.spines["bottom"].set_visible(False); ax.tick_params(axis="x", length=0)
ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"\\${v:.0f}M"))
ax.set_xlabel("Salary paid at headline AAV, through 2026 (grey: years 1-5; color: after year 5)")
save(fig, "contract_length_limit")

print("charts written")
