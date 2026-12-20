class_name SquadDirector
extends Node
## Coordinates all living bots: flank/hold slots around the player, firing tokens (so they
## don't all shoot at once), and blast warnings (dodge incoming rockets/cores).

const MAX_RANGED_FIRERS := 2

var nav: NavGrid
var player: Player = null
var bots: Array[BotBase] = []
var combat_active := false
var difficulty := 1.0
var wave := 0
var _token_holders: Array = []
var _slot_phase: Dictionary = {}
var _reassign_t := 0.0
var _drift := 0.0
var _rng := RandomNumberGenerator.new()
var _order_counter := 0


func _ready() -> void:
	add_to_group("squad_director")
	_rng.seed = 20261220
	nav = NavGrid.new()


func register(bot: BotBase) -> void:
	if not bots.has(bot):
		bots.append(bot)
	bot.squad = self
	if bot.nav == null:
		bot.nav = nav
	_slot_phase[bot.get_instance_id()] = {
		"angle0": _rng.randf() * TAU,
		"speed": _rng.randf_range(0.07, 0.18),
		"order": _order_counter,
	}
	_order_counter += 1


func unregister(bot: Node) -> void:
	bots.erase(bot)
	_token_holders.erase(bot)
	_slot_phase.erase(bot.get_instance_id())


func alive_bots() -> Array[BotBase]:
	var out: Array[BotBase] = []
	for b: Variant in bots:
		if is_instance_valid(b) and (b as BotBase).alive:
			out.append(b as BotBase)
	return out


func alive_count() -> int:
	return alive_bots().size()


func clear() -> void:
	for b: Variant in bots:
		if is_instance_valid(b):
			(b as Node).queue_free()
	bots.clear()
	_token_holders.clear()
	_slot_phase.clear()


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	if not combat_active or player == null:
		return
	_drift += delta
	_reassign_t -= delta
	if _reassign_t <= 0.0:
		_reassign_t = 0.45
		_assign_slots()


func _assign_slots() -> void:
	var alive := alive_bots()
	var ranged: Array[BotBase] = []
	for b in alive:
		if b.kind == "trooper" or b.kind == "bulwark":
			ranged.append(b)
	ranged.sort_custom(
		func(a: BotBase, b: BotBase) -> bool:
			var oa: int = int(
				(_slot_phase.get(a.get_instance_id(), {}) as Dictionary).get("order", 0)
			)
			var ob: int = int(
				(_slot_phase.get(b.get_instance_id(), {}) as Dictionary).get("order", 0)
			)
			return oa < ob
	)
	var n := ranged.size()
	for i in n:
		var b: BotBase = ranged[i]
		var info: Dictionary = _slot_phase.get(b.get_instance_id(), {"angle0": 0.0, "speed": 0.1})
		var angle := (
			float(info.angle0) + _drift * float(info.speed) + TAU * float(i) / float(maxi(n, 1))
		)
		var pref := 11.0
		if b.kind == "bulwark":
			pref = 8.0
		elif b.kind == "trooper":
			pref = clampf(float(b.get("desired_range")), 8.0, 15.0)
		var target := Vector3(
			player.global_position.x + cos(angle) * pref,
			0.0,
			player.global_position.z + sin(angle) * pref
		)
		target = nav.clamp_free_point(target)
		b.desired_pos = target
		b.has_desired = true
	for b in alive:
		if b.kind == "stinger" or b.kind == "sapper" or b.kind == "warden":
			b.desired_pos = Vector3(player.global_position.x, 0.0, player.global_position.z)
			b.has_desired = true


func try_begin_attack(bot: Node) -> bool:
	if bot is BotBase and (bot as BotBase).is_heavy:
		return true
	var kept: Array = []
	for b: Variant in _token_holders:
		if is_instance_valid(b) and (b as BotBase).alive and (b as BotBase).attack_active:
			kept.append(b)
	_token_holders = kept
	if _token_holders.has(bot):
		return true
	if _token_holders.size() >= MAX_RANGED_FIRERS:
		return false
	_token_holders.append(bot)
	return true


func end_attack(bot: Node) -> void:
	_token_holders.erase(bot)


func alert_blast_warning(
	pos: Vector3, radius: float, source: Node = null, _delay: float = 1.0
) -> void:
	for b in alive_bots():
		b.on_blast_warning(pos, radius, source)


func nearest_bot(from_pos: Vector3, max_dist: float = 50.0, exclude: Node = null) -> BotBase:
	var best: BotBase = null
	var best_d := max_dist
	var best_vis: BotBase = null
	var best_vis_d := max_dist
	var space: PhysicsDirectSpaceState3D = null
	var root := get_tree().root
	if root != null and root.world_3d != null:
		space = root.world_3d.direct_space_state
	for b in alive_bots():
		if b == exclude:
			continue
		var c := b.blast_center()
		var d := from_pos.distance_to(c)
		if d < best_d:
			best_d = d
			best = b
		if d < best_vis_d and space != null:
			var q := PhysicsRayQueryParameters3D.create(from_pos, c, 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				best_vis_d = d
				best_vis = b
	return best_vis if best_vis != null else best
