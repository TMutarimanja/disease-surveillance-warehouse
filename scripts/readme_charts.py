"""Make the README charts.

Style follows "Storytelling with Data": one takeaway title per chart, gray for
context, one accent color for the point, no gridlines, direct labels.

The numbers come from the query outputs saved in
analysis/seasonal_patterns.ipynb (v_seasonality_summary, v_condition_yearly
and v_state_incidence), so this script runs without the database.

Run from the repo root:  python3 scripts/readme_charts.py
"""
from pathlib import Path

import matplotlib.pyplot as plt

OUT = Path("images")
ACCENT, WARM, GRAY, LIGHT, INK, INK2 = "#257de0", "#e8590c", "#c9c9c9", "#ececec", "#222222", "#6b6b6b"
plt.rcParams.update({
    "font.family": ["Helvetica", "Arial", "DejaVu Sans"],
    "font.size": 11, "text.color": INK,
    "axes.edgecolor": GRAY, "axes.labelcolor": INK2,
    "xtick.color": INK2, "ytick.color": INK2,
    "figure.facecolor": "white", "axes.facecolor": "white",
})


def header(fig, title, subtitle=None, source=None, sub_y=0.885):
    fig.text(0.02, 0.97, title, fontsize=16, fontweight="bold", va="top")
    if subtitle:
        fig.text(0.02, sub_y, subtitle, fontsize=11.5, color=INK2, va="top")
    if source:
        fig.text(0.02, 0.02, source, fontsize=9, color=INK2)


def clean(ax, keep=()):
    for side in ["top", "right", "left", "bottom"]:
        if side not in keep:
            ax.spines[side].set_visible(False)
    ax.tick_params(length=0)


# 1. When does each disease peak? ---------------------------------------------
# (name, peak month 1-12, peak month vs an average month)
peaks = [
    ("Pneumococcal disease", 1, 1.57),
    ("H. influenzae (invasive)", 1, 1.30),
    ("Cyclospora (food parasite)", 7, 4.96),
    ("Campylobacter", 7, 1.37),
    ("Salmonella", 8, 1.64),
    ("E. coli (STEC)", 8, 1.62),
    ("Cryptosporidium", 8, 1.85),
    ("West Nile virus", 9, 5.11),
]
months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

fig, ax = plt.subplots(figsize=(10, 5.6))
fig.subplots_adjust(left=0.25, right=0.97, top=0.77, bottom=0.1)
for row, (name, m, idx) in enumerate(peaks):
    y = len(peaks) - 1 - row
    color = ACCENT if m == 1 else WARM
    ax.plot([1, 12], [y, y], color=LIGHT, linewidth=1.5, zorder=1)
    ax.scatter(m, y, s=60 + idx * 70, color=color, zorder=2)
    ax.text(m + 0.35, y, f"{idx:.1f}×", va="center", fontsize=11, color=INK2)
ax.set_yticks(range(len(peaks)), [p[0] for p in peaks][::-1], fontsize=11.5)
ax.set_xticks(range(1, 13), months)
ax.set_xlim(0.5, 12.5)
ax.axvspan(6.5, 9.5, color="#fff3eb", zorder=0)
ax.text(8, len(peaks) - 0.35, "Summer", ha="center", color=WARM, fontweight="bold")
ax.text(1, len(peaks) - 0.35, "Winter", ha="center", color=ACCENT, fontweight="bold")
ax.set_ylim(-0.6, len(peaks) - 0.1)
clean(ax)
header(fig, "Most seasonal diseases peak in summer;\npneumonia-type infections peak in January",
       "Peak month for each disease, and how many times an average month it reaches",
       "Bigger dot = stronger peak. U.S., 2022–2025. Source: CDC NNDSS weekly data.", sub_y=0.865)
fig.savefig(OUT / "seasonal-heatmap.png", dpi=150)
plt.close(fig)

# 2. Whooping cough and measles by year -------------------------------------
years = [2022, 2023, 2024, 2025]
pertussis = [862, 2512, 11143, 8984]
measles = [15, 11, 56, 676]

fig, axes = plt.subplots(1, 2, figsize=(10, 4.8))
fig.subplots_adjust(left=0.03, right=0.98, top=0.66, bottom=0.12, wspace=0.25)
for ax, vals, name, hi in [(axes[0], pertussis, "Whooping cough (pertussis)", 2024),
                           (axes[1], measles, "Measles", 2025)]:
    ax.bar(range(4), vals, color=[ACCENT if y == hi else GRAY for y in years], width=0.62)
    for i, (y, v) in enumerate(zip(years, vals)):
        ax.text(i, v + max(vals) * 0.03, f"{v:,}", ha="center", fontsize=12,
                fontweight="bold" if y == hi else "normal", color=INK if y == hi else INK2)
    ax.set_xticks(range(4), years, fontsize=11.5)
    ax.set_yticks([])
    ax.set_ylim(0, max(vals) * 1.15)
    ax.set_title(name, loc="left", fontsize=12.5, fontweight="bold", color=INK, pad=12)
    clean(ax, keep=("bottom",))
header(fig, "Whooping cough rose 13× from 2022 to 2024,\nand measles jumped to 676 cases in 2025",
       "Reported cases per year in the U.S.",
       "Weekly provisional counts, which are lower than CDC's final totals. Source: CDC NNDSS.", sub_y=0.83)
fig.savefig(OUT / "pertussis-measles.png", dpi=150)
plt.close(fig)

# 3. Whooping cough rate by state, 2024 --------------------------------------
states = ["Alaska", "Nebraska", "Ohio", "Oklahoma", "Pennsylvania", "Colorado", "Arkansas",
          "Maine", "New York", "Arizona"]
rates = [43.58, 17.90, 14.42, 11.49, 11.17, 9.57, 9.33, 8.95, 8.21, 7.13]
us = 3.3

fig, ax = plt.subplots(figsize=(10, 5.6))
fig.subplots_adjust(left=0.15, right=0.95, top=0.76, bottom=0.08)
y = list(range(len(states)))[::-1]
ax.barh(y, rates, color=[ACCENT] + [GRAY] * (len(states) - 1), height=0.62)
for yi, v, s in zip(y, rates, states):
    ax.text(v + 0.6, yi, f"{v:.1f}", va="center", fontsize=12,
            fontweight="bold" if s == "Alaska" else "normal", color=INK if s == "Alaska" else INK2)
ax.axvline(us, color=INK2, linewidth=1, zorder=0)
ax.text(us + 0.4, -0.9, f"U.S. average: {us}", color=INK2, fontsize=10.5)
ax.set_yticks(y, states, fontsize=11.5)
ax.set_xticks([])
ax.set_ylim(-1.2, len(states) - 0.4)
clean(ax)
header(fig, "Alaska's whooping cough rate was 13 times the U.S. average in 2024",
       "Cases per 100,000 people, 10 highest states",
       "NYC is counted in New York State. Population: Census 2025 estimates. Source: CDC NNDSS.")
fig.savefig(OUT / "pertussis-by-state.png", dpi=150)
plt.close(fig)

print("saved charts to", OUT)
