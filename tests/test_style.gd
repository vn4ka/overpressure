extends RefCounted
## Style rank maths.


func test_rank_thresholds() -> Array:
	var ok: bool = (
		Style.rank_index_for(0.0) == 0
		and Style.rank_index_for(79.9) == 0
		and Style.rank_index_for(80.0) == 1
		and Style.rank_index_for(380.0) == 3
		and Style.rank_index_for(620.0) == 4
		and Style.rank_index_for(5000.0) == 6
	)
	return [ok, "rank thresholds broken"]


func test_rank_names_and_colors() -> Array:
	var ok: bool = (
		Style.rank_name(0.0) == "D"
		and Style.rank_name(700.0) == "S"
		and Style.rank_name(99999.0) == "SSS"
		and Style.RANKS.size() == Style.COLORS.size()
		and Style.THRESHOLDS.size() == Style.RANKS.size()
	)
	return [ok, "rank names/colors mismatch"]


func test_tier_progress() -> Array:
	var ok: bool = (
		is_zero_approx(Style.tier_progress(0.0))
		and absf(Style.tier_progress(40.0) - 0.5) < 0.01
		and is_equal_approx(Style.tier_progress(140.0), 0.5)
		and is_equal_approx(Style.tier_progress(5000.0), 1.0)
	)
	return [ok, "tier progress wrong"]


func test_points_positive_for_all_scoring_events() -> Array:
	for key: String in [
		"kill",
		"kill_heavy",
		"parry",
		"parry_kill",
		"wave_rider",
		"airburst",
		"weakpoint",
		"double_kill",
		"triple_kill",
		"multi_kill",
		"wave_clear",
		"barrel_kill"
	]:
		if float(Style.POINTS.get(key, 0.0)) <= 0.0:
			return [false, "missing style points for " + key]
	return [true, ""]
