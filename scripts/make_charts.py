"""Build README/report charts from outputs/*.csv. Run after build.sh."""
import csv, matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
def rows(p): return list(csv.DictReader(open(p)))
plt.rcParams.update({"font.size": 11, "axes.spines.top": False, "axes.spines.right": False})

# 1. Payroll-wins correlation by season with 95% CI, 2020 highlighted
r = [x for x in rows("outputs/12_long_run_payroll_vs_wins.csv") if x["sample"].startswith("Season ")]
yrs = [int(x["sample"].split()[1]) for x in r]
rv = [float(x["r_win_pct"]) for x in r]
lo = [float(x["r_win_ci_low"]) for x in r]; hi = [float(x["r_win_ci_high"]) for x in r]
pooled = [float(x["r_win_pct"]) for x in rows("outputs/12_long_run_payroll_vs_wins.csv") if x["sample"].startswith("Pooled 2006-2026 excluding")][0]
fig, ax = plt.subplots(figsize=(10, 4.8))
for y, v, a, b in zip(yrs, rv, lo, hi):
    c = "#C41E3A" if y == 2020 else "#0C2340"
    ax.plot([y, y], [a, b], color=c, alpha=.45, lw=3)
    ax.plot(y, v, "o", color=c, ms=7)
ax.axhline(0, color="#888", lw=1)
ax.axhline(pooled, color="#0C2340", ls="--", lw=1)
ax.text(2006.2, pooled + .03, f"Pooled 2006-2026 excl. 2020: r = {pooled:.2f}", color="#0C2340")
ax.annotate("2020: 60 games,\nprorated pay", xy=(2020, rv[yrs.index(2020)]), xytext=(2016.6, -0.33),
            color="#C41E3A", arrowprops=dict(arrowstyle="->", color="#C41E3A"))
ax.set_xticks(yrs); ax.set_xticklabels([str(y)[2:] for y in yrs])
ax.set_ylabel("Correlation, opening-day payroll vs win %"); ax.set_ylim(-.4, .9)
ax.set_title("Payroll and winning, 2006-2026 (bars = 95% confidence interval)", loc="left")
fig.tight_layout(); fig.savefig("docs/img/long_run_correlation.png", dpi=160); plt.close(fig)

# 2. Spending concentration: top-5 share of league opening-day payroll
c = rows("outputs/16_spending_concentration.csv")
yrs = [int(x["season"]) for x in c]; t5 = [float(x["top5_share_pct"]) for x in c]
fig, ax = plt.subplots(figsize=(10, 4.4))
ax.bar(yrs, t5, color=["#C41E3A" if y == 2020 else "#0C2340" for y in yrs])
ax.axhline(100 * 5 / 30, color="#888", ls="--", lw=1); ax.text(2006, 14.2, "Equal split = 16.7%", color="#333", bbox=dict(facecolor="white", edgecolor="none", pad=2))
ax.set_ylim(0, 33); ax.set_xticks(yrs); ax.set_xticklabels([str(y)[2:] for y in yrs])
for y, v in zip(yrs, t5):
    if y in (2018, 2026): ax.text(y, v + .5, f"{v:.1f}%", ha="center")
ax.set_ylabel("Top-5 clubs' share of payroll (%)")
ax.set_title("Share of league opening-day payroll spent by the five biggest payrolls", loc="left")
fig.tight_layout(); fig.savefig("docs/img/spending_concentration.png", dpi=160); plt.close(fig)

# 3. Cardinals payroll index 2006-2026
s = rows("outputs/20_cardinals_long_run.csv")
yrs = [int(x["season"]) for x in s]; idx = [float(x["payroll_index"]) for x in s]
fig, ax = plt.subplots(figsize=(10, 4.4))
ax.plot(yrs, idx, "-o", color="#C41E3A", lw=2)
ax.axhline(1, color="#888", ls="--", lw=1); ax.text(2006, 1.02, "League average", color="#555")
ax.annotate(f"2026: {idx[-1]:.2f}x", xy=(2026, idx[-1]), xytext=(2022.3, .55), arrowprops=dict(arrowstyle="->"))
ax.set_ylim(.4, 1.4); ax.set_xticks(yrs); ax.set_xticklabels([str(y)[2:] for y in yrs])
ax.set_ylabel("Opening-day payroll / league average")
ax.set_title("Cardinals opening-day payroll relative to the league, 2006-2026", loc="left")
fig.tight_layout(); fig.savefig("docs/img/cardinals_payroll_index.png", dpi=160); plt.close(fig)
print("charts written")
