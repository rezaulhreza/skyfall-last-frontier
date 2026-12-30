class_name Cosmetics
## Appearance only. Unlocked by level, never by payment, and never any stats.
const CLOTH := {
	vale = [["Tidewater", Color(0.10, 0.46, 0.50), 1], ["Ember", Color(0.80, 0.34, 0.16), 2], ["Moss", Color(0.36, 0.48, 0.20), 4], ["Night watch", Color(0.16, 0.18, 0.30), 7]],
	kestra = [["Signal red", Color(0.86, 0.27, 0.16), 1], ["Glacier", Color(0.55, 0.76, 0.86), 2], ["Marigold", Color(0.94, 0.66, 0.16), 4], ["Orchid", Color(0.62, 0.28, 0.58), 7]],
	orso = [["Harvest", Color(0.86, 0.58, 0.20), 1], ["Slate", Color(0.36, 0.44, 0.54), 2], ["Pine", Color(0.16, 0.42, 0.30), 4], ["Brick", Color(0.64, 0.24, 0.18), 7]],
	mira = [["Iris", Color(0.45, 0.30, 0.72), 1], ["Coral", Color(0.95, 0.48, 0.40), 2], ["Lagoon", Color(0.12, 0.58, 0.60), 4], ["Chalk", Color(0.88, 0.85, 0.78), 7]]}
static func level() -> int: return 1 + int(Settings.stats.xp / 400.0)
static func cloth(h: String, i: int) -> Color: return CLOTH[h][clampi(i, 0, 3)][1]
static func unlocked(h: String, i: int) -> bool: return level() >= CLOTH[h][i][2]
