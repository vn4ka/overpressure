class_name BotFactory
extends RefCounted
## Creates bots by kind name (used by the wave spawner and debug helpers).


static func create(kind: String) -> BotBase:
	match kind:
		"trooper":
			return Trooper.new()
		"stinger":
			return Stinger.new()
		"sapper":
			return Sapper.new()
		"bulwark":
			return Bulwark.new()
		"warden":
			return Warden.new()
	push_error("BotFactory: unknown bot kind '%s'" % kind)
	return Trooper.new()
