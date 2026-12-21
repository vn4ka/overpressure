class_name Style
extends RefCounted
## Style rank maths (pure helpers, unit-testable). Ranks D..SSS drive HUD + small buffs.

const RANKS: Array[String] = ["D", "C", "B", "A", "S", "SS", "SSS"]
const THRESHOLDS: Array[float] = [0.0, 80.0, 200.0, 380.0, 620.0, 900.0, 1250.0]
const COLORS: Array[Color] = [
	Color(0.62, 0.66, 0.72),
	Color(0.45, 0.75, 0.85),
	Color(0.35, 0.62, 1.0),
	Color(0.95, 0.82, 0.25),
	Color(1.0, 0.55, 0.15),
	Color(1.0, 0.25, 0.15),
	Color(1.0, 0.92, 0.55),
]

## Style points for each event kind.
const POINTS := {
	"kill": 100.0,
	"kill_heavy": 300.0,
	"parry": 180.0,
	"parry_kill": 140.0,
	"wave_rider": 70.0,
	"airburst": 90.0,
	"core_snipe": 120.0,
	"weakpoint": 40.0,
	"double_kill": 60.0,
	"triple_kill": 100.0,
	"multi_kill": 150.0,
	"close_call": 50.0,
	"wave_clear": 120.0,
	"barrel_kill": 40.0,
	"slam": 60.0,
	"slam_aerial": 90.0,
	"blade_kill": 50.0,
	"thump_kill": 35.0,
	"relay": 150.0,
	"kill_elite": 180.0,
	"boss_kill": 800.0,
	"wave_parry": 250.0,
	"pressure_vent": 300.0,
	"wave_dash": 90.0,
	"disarm": 150.0,
	"relay_overload": 200.0,
	"line_rider": 120.0,
	"data_core": 180.0,
}


static func rank_index_for(points: float) -> int:
	var idx := 0
	for i in THRESHOLDS.size():
		if points >= THRESHOLDS[i]:
			idx = i
		else:
			break
	return idx


static func rank_name(points: float) -> String:
	return RANKS[rank_index_for(points)]


static func next_threshold(points: float) -> float:
	var idx := rank_index_for(points)
	if idx + 1 >= THRESHOLDS.size():
		return THRESHOLDS[THRESHOLDS.size() - 1]
	return THRESHOLDS[idx + 1]


## 0..1 progress inside the current rank tier (1.0 at SSS).
static func tier_progress(points: float) -> float:
	var idx := rank_index_for(points)
	if idx + 1 >= THRESHOLDS.size():
		return 1.0
	var lo := THRESHOLDS[idx]
	var hi := THRESHOLDS[idx + 1]
	return clampf((points - lo) / maxf(hi - lo, 0.001), 0.0, 1.0)
