"""Make the README charts (style: Storytelling with Data, Knaflic 2015).

Takeaway title, axis titles at the top left, gray for context, one accent
color for the point, no gridlines, labels in the same color as their data.
Numbers come from the query outputs saved in analysis/seasonal_patterns.ipynb,
so this runs without the database.

Run from the repo root:  python3 scripts/readme_charts.py
"""
import matplotlib.pyplot as plt

BLUE, ORANGE, GRAY, LIGHT, DARK = "#257de0", "#e8590c", "#c9c9c9", "#ececec", "#6b6b6b"
plt.rcParams.update({"font.family": ["Helvetica", "Arial"], "font.size": 11,
                     "text.color": DARK, "axes.labelcolor": DARK,
                     "xtick.color": DARK, "ytick.color": DARK})


def finish(fig, ax, title, source, path, xlabel=None, ylabel=None, so_what=None):
    """Title top left, axis titles top left, optional action line, no clutter, save."""
    fig.suptitle(title, x=0.02, ha="left", fontsize=16, fontweight="bold", color="#222")
    fig.text(0.02, 0.02, source, fontsize=10)
    if so_what:  # the action we want the reader to take
        fig.text(0.02, 0.075, "So what: " + so_what, fontsize=12, fontweight="bold", color="#222")
    for a in fig.axes:
        for side in ["top", "right", "left"]:
            a.spines[side].set_visible(False)
        a.spines["bottom"].set_color(GRAY)
        a.tick_params(length=0)
    if xlabel:
        ax.set_xlabel(xlabel, loc="left")
    if ylabel:
        ax.set_ylabel(ylabel, loc="top")
    fig.savefig(path, dpi=150)
    plt.close(fig)


# 1. When does each disease peak?  (name, peak month, peak vs an average month)
peaks = [("West Nile virus", 9, 5.11), ("Cryptosporidium", 8, 1.85), ("E. coli (STEC)", 8, 1.62),
         ("Salmonella", 8, 1.64), ("Campylobacter", 7, 1.37), ("Cyclospora (food parasite)", 7, 4.96),
         ("H. influenzae (invasive)", 1, 1.30), ("Pneumococcal disease", 1, 1.57)]

fig, ax = plt.subplots(figsize=(8.5, 5.4))
fig.subplots_adjust(left=0.28, right=0.97, top=0.82, bottom=0.22)
ax.axvspan(6.5, 9.5, color="#fff3eb")
for y, (name, month, idx) in enumerate(peaks):
    color = BLUE if month == 1 else ORANGE
    ax.plot([1, 12], [y, y], color=LIGHT, zorder=1)
    ax.scatter(month, y, s=60 + idx * 70, color=color, zorder=2)
    ax.text(month + 0.4, y, f"{idx:.1f}×", va="center", color=color, fontweight="bold")
ax.text(8, len(peaks) - 0.4, "Summer", ha="center", color=ORANGE, fontweight="bold")
ax.text(1, len(peaks) - 0.4, "Winter", ha="center", color=BLUE, fontweight="bold")
ax.set_yticks(range(len(peaks)), [p[0] for p in peaks])
ax.set_xticks(range(1, 13), ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])
ax.set_xlim(0.5, 12.5)
ax.set_ylim(-0.6, len(peaks))
ax.spines["bottom"].set_visible(False)
finish(fig, ax, "Most seasonal diseases peak in summer;\npneumonia-type infections peak in January",
       "Label = cases in the peak month vs an average month. U.S., 2022–2025. Source: CDC NNDSS.",
       "images/seasonal-heatmap.png", xlabel="Month with the most cases", ylabel="Disease",
       so_what="plan food-safety inspections for July to September.")

# 2. Whooping cough and measles by year
years = [2022, 2023, 2024, 2025]
fig, axes = plt.subplots(1, 2, figsize=(8.5, 4.6))
fig.subplots_adjust(left=0.08, right=0.98, top=0.78, bottom=0.23, wspace=0.3)
for ax, vals, name, peak in [(axes[0], [862, 2512, 11143, 8984], "Whooping cough", 2024),
                             (axes[1], [15, 11, 56, 676], "Measles", 2025)]:
    colors = [BLUE if y == peak else GRAY for y in years]
    ax.bar(range(4), vals, color=colors, width=0.62)
    for i, (v, c) in enumerate(zip(vals, colors)):
        ax.text(i, v + max(vals) * 0.03, f"{v:,}", ha="center", fontsize=12,
                fontweight="bold" if c == BLUE else "normal", color=c if c == BLUE else DARK)
    ax.set_xticks(range(4), years)
    ax.set_yticks([])
    ax.set_title(name, loc="left", fontsize=13, fontweight="bold", color="#222")
    ax.set_ylabel("Cases reported", loc="top")
    ax.set_xlabel("Year", loc="left")
finish(fig, axes[0], "Whooping cough rose 13× from 2022 to 2024,\nand measles jumped to 676 cases in 2025",
       "U.S. weekly provisional counts, lower than CDC's final totals. Source: CDC NNDSS.",
       "images/pertussis-measles.png",
       so_what="make vaccination messaging for whooping cough and measles a priority.")

# 3. Whooping cough rate by state, 2024 (10 highest)
states = ["Arizona", "New York", "Maine", "Arkansas", "Colorado", "Pennsylvania", "Oklahoma",
          "Ohio", "Nebraska", "Alaska"]
rates = [7.13, 8.21, 8.95, 9.33, 9.57, 11.17, 11.49, 14.42, 17.90, 43.58]
colors = [GRAY] * 9 + [BLUE]

fig, ax = plt.subplots(figsize=(8.5, 5.2))
fig.subplots_adjust(left=0.18, right=0.95, top=0.86, bottom=0.17)
ax.barh(states, rates, color=colors, height=0.62)
for y, (v, c) in enumerate(zip(rates, colors)):
    ax.text(v + 0.6, y, f"{v:.1f}", va="center", fontsize=12,
            fontweight="bold" if c == BLUE else "normal", color=c if c == BLUE else DARK)
ax.axvline(3.3, color=DARK, linewidth=1, zorder=0)
ax.text(3.7, -0.9, "U.S. average: 3.3", fontsize=10.5)
ax.set_ylim(-1.2, 9.6)
ax.set_xticks([])
finish(fig, ax, "Alaska's whooping cough rate was 13 times the U.S. average in 2024",
       "NYC is counted in New York State. Population: Census 2025 estimates. Source: CDC NNDSS.",
       "images/pertussis-by-state.png", xlabel="Cases per 100,000 people", ylabel="State")
