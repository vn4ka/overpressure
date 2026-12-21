class_name BotFactory
extends RefCounted
## Creates bots by kind name (used by the wave spawner and debug helpers).
## `<kind>_elite` spawns the base archetype with the elite modifier (gold trim, 1.6x HP,
## 1.25x damage, longer bursts).


static func create(kind: String) -> BotBase:
	var elite := kind.ends_with("_elite")
	var base_kind := kind.trim_suffix("_elite") if elite else kind
	var bot: BotBase = null
	match base_kind:
		"trooper":
			bot = Trooper.new()
		"stinger":
			bot = Stinger.new()
		"sapper":
			bot = Sapper.new()
		"bulwark":
			bot = Bulwark.new()
		"warden":
			bot = Warden.new()
		"overpressure_core":
			bot = OverpressureCore.new()
		_:
			push_error("BotFactory: unknown bot kind '%s'" % kind)
			bot = Trooper.new()
	bot.elite = elite
	return bot
