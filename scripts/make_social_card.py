"""Draw the 1200x627 link-preview card (docs/img/social_card.png) used for og:image and LinkedIn."""
import csv
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager

names = {f.name for f in font_manager.fontManager.ttflist}
fam = next((n for n in ("Arial", "Liberation Sans", "Helvetica") if n in names), "DejaVu Sans")
plt.rcParams.update({"font.family": fam})
INK, MUTED, LIGHT, BLUE, ORANGE = "#000000", "#555555", "#c4c4c4", "#1f5fae", "#d9661f"

q = list(csv.DictReader(open("outputs/21_long_run_quartiles.csv")))
titles = [int(x["titles"]) for x in q]
post = [float(x["postseason_rate_pct"]) for x in q]

fig = plt.figure(figsize=(12, 6.27), dpi=100)
fig.patch.set_facecolor("white")
fig.add_artist(plt.Rectangle((0, .955), 1, .045, transform=fig.transFigure, color=BLUE))
fig.text(.055, .855, "MLB payroll study  \u00b7  21 seasons, 2006\u20132026", fontsize=19, color=MUTED)
fig.text(.055, .735, "Top payrolls won", fontsize=46, weight="bold", color=INK)
fig.text(.055, .615, "10 of 20 titles.", fontsize=46, weight="bold", color=BLUE)
fig.text(.055, .505, "The top quarter of payrolls won half the World Series", fontsize=17.5, color=INK)
fig.text(.055, .455, "since 2006. The bottom quarter won none, yet payroll", fontsize=17.5, color=INK)
fig.text(.055, .405, "explains only 13% of the variation in wins.", fontsize=17.5, color=INK)
fig.text(.055, .29, "What the proposed 2028 salary floor would change,", fontsize=16, color=MUTED)
fig.text(.055, .245, "and why the Cardinals are 0.57x the league average.", fontsize=16, color=MUTED)

ax = fig.add_axes([.67, .25, .28, .55])
labels = ["Top", "2nd", "3rd", "Bottom"]
ax.barh(range(4), titles, color=[BLUE, LIGHT, LIGHT, LIGHT], height=.64)
ax.invert_yaxis(); ax.set_xlim(0, 12.5)
ax.set_yticks(range(4)); ax.set_yticklabels(labels, fontsize=17, color=INK)
for i, v in enumerate(titles):
    ax.text(v + .3, i, str(v), va="center", fontsize=24, weight="bold", color=BLUE if i == 0 else (ORANGE if v == 0 else INK))
for s in ax.spines.values(): s.set_visible(False)
ax.tick_params(length=0); ax.set_xticks([])
ax.set_title("World Series titles by payroll quartile", fontsize=14.5, color=MUTED, loc="left", pad=14)

fig.add_artist(plt.Line2D([.055, .945], [.15, .15], transform=fig.transFigure, color=INK, lw=1.2))
fig.text(.055, .075, "Michael Uretzky", fontsize=17, weight="bold", color=INK)
fig.text(.945, .075, "PostgreSQL  \u00b7  630 club-seasons  \u00b7  Built during the 2026 lockout", fontsize=15, color=MUTED, ha="right")
fig.savefig("docs/img/social_card.png", dpi=100, facecolor="white")
print("docs/img/social_card.png written")
