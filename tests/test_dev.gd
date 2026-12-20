extends RefCounted
## Unit tests for the Dev autoload helpers (CLI parsing, comparisons, metrics math).


func test_parse_args_space_and_equals_forms() -> Array:
	var parsed := Dev._parse_args(
		PackedStringArray(
			["--playtest", "smoke.json", "--playtest-out=out/dir", "--overlay", "--mute"]
		)
	)
	var ok: bool = (
		str(parsed.get("playtest", "")) == "smoke.json"
		and str(parsed.get("playtest_out", "")) == "out/dir"
		and bool(parsed.get("overlay", false))
		and bool(parsed.get("mute", false))
	)
	return [ok, "unexpected parse result: %s" % str(parsed)]


func test_parse_args_ignores_positional() -> Array:
	var parsed := Dev._parse_args(PackedStringArray(["foo", "--no-overlay"]))
	return [
		parsed.size() == 1 and bool(parsed.get("no_overlay", false)), "unexpected: %s" % str(parsed)
	]


func test_compare_numeric_ops() -> Array:
	var ok: bool = (
		Dev._compare(5.0, 3, ">", 0.001)
		and Dev._compare(3, 3.0, "==", 0.001)
		and not Dev._compare(2.0, 3.0, ">=", 0.001)
		and Dev._compare(-1.5, 0.0, "<", 0.001)
		and Dev._compare(1.0, 1.0005, "approx", 0.001)
	)
	return [ok, "numeric comparison logic is wrong"]


func test_compare_string_and_truthy() -> Array:
	var ok: bool = (
		Dev._compare("idle", "idle", "==", 0.001)
		and Dev._compare("idle", "run", "!=", 0.001)
		and not Dev._compare("idle", "run", "==", 0.001)
		and Dev._compare(1, true, "truthy", 0.001)
		and not Dev._compare(0, true, "truthy", 0.001)
	)
	return [ok, "string/truthy comparison logic is wrong"]


func test_percentile_and_format() -> Array:
	var values: Array[float] = [1.0, 2.0, 3.0, 4.0, 100.0]
	var ok: bool = (
		is_equal_approx(Dev._percentile(values, 0.0), 1.0)
		and is_equal_approx(Dev._percentile(values, 0.5), 3.0)
		and is_equal_approx(Dev._percentile(values, 1.0), 100.0)
		and Dev._fmt_int(1234567) == "1,234,567"
	)
	return [ok, "percentile/format helpers are wrong"]
