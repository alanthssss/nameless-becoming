extends SceneTree

const Encounter = preload("res://pond_pearl/encounter.gd")
const Coast = preload("res://region_greybox/layout.gd")
const Map = preload("res://region_game/layout.gd")
var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", message)

func approach(e) -> void:
	e.step(0.32, -e.inward)

func finish_phase(e, duration: float) -> void:
	e.step(duration - e.phase_time + 0.000001, Vector2.ZERO)

func verify_site() -> void:
	var e := Encounter.new()
	var reference := Map.PLATE.position + Map.PLATE.size * Vector2(396, 356) / Vector2(780, 451)
	var coast: PackedVector2Array = e.layout.coast
	var closest := INF
	for i in coast.size():
		closest = minf(closest, Coast.segment_distance(reference, coast[i], coast[(i + 1) % coast.size()]))
	check(absf(e.shore.distance_to(reference) - closest) < 0.005, "shell lip is the nearest point on the existing pond shore")
	check(Coast.walkable(e.layout, e.shore + e.inward * 24.0), "inward side leaves clearance for the bee")
	check(not Coast.walkable(e.layout, e.shell_center, 0), "shell body sits on water side")
	check(Coast.walkable(e.layout, e.bee) and e.bee.distance_to(e.shore) > e.NOTICE_RADIUS, "normal entry is on land outside sensing distance")
	e.step(1.0, Vector2.ZERO)
	check(e.state == "idle" and not e.pulse(e.facing), "waiting at spawn gives no pearl")
	e.step(1.5, -e.inward)
	check(Coast.walkable(e.layout, e.bee) and e.bee.distance_to(e.shore) >= Coast.BODY_RADIUS - 0.01,
		"the same collision boundary still stops the bee at the water")

func verify_dodge_and_reward() -> void:
	var e := Encounter.new()
	approach(e)
	check(e.state == "warn", "normal movement triggers a warning")
	var warning := e.jet_direction
	check(not e.pulse(e.bee.direction_to(e.shore)), "closed shell rejects a pulse")
	e.step(0.13, e.inward.orthogonal())
	check(e.jet_direction.is_equal_approx(warning), "warning locks direction before the sideways dodge")
	finish_phase(e, e.WARN_TIME)
	check(e.state == "jet" and not e.pulse(e.bee.direction_to(e.shore)), "the travelling water line precedes opening")
	check(absf(e.jet_tail().distance_to(e.jet_tip()) - e.JET_STREAK) < 0.01, "visible water streak matches the collision length")
	finish_phase(e, e.JET_TIME)
	check(e.state == "open" and e.hits == 0, "a sideways dodge remains safe with a full jet in one time step")
	var aim := e.bee.direction_to(e.shore)
	check(not e.pulse(-aim) and not e.pulse(Vector2.ZERO) and e.pearls == 0, "wrong or absent aim cannot claim a pearl")
	check(e.bee.distance_to(e.shore) <= e.PULSE_RADIUS and e.pulse(aim), "reachable open shell grants a pearl on a directed pulse")
	check(e.state == "done" and e.pearls == 1 and not e.pulse(aim), "the shell shuts and settles one award")
	e.step(6.0, Vector2.ZERO)
	check(e.state == "done" and e.pearls == 1, "completed practice never awards again")
	e.reset()
	check(e.state == "idle" and e.pearls == 0 and e.hits == 0 and e.hit_flash == 0, "replay resets only the practice model")

func verify_hit_and_retry() -> void:
	var e := Encounter.new()
	approach(e)
	finish_phase(e, e.WARN_TIME)
	var previous := e.bee
	e.step(0.34, Vector2.ZERO)
	check(e.hits == 1 and e.hit_flash > 0 and e.bee.distance_to(previous) > 30,
		"holding still in the water line produces one visible, legal push")
	check(Coast.walkable(e.layout, e.bee), "knockback respects movement clearance")
	finish_phase(e, e.JET_TIME)
	check(e.hits == 1 and e.state == "open", "one water line cannot hit twice")
	check(e.bee.distance_to(e.shore) > e.PULSE_RADIUS and not e.pulse(e.bee.direction_to(e.shore)),
		"the pushed bee must come back into reach")
	finish_phase(e, e.OPEN_TIME)
	check(e.state == "cooldown" and e.hit_flash == 0 and e.pearls == 0, "missing the opening gives no material")
	finish_phase(e, e.COOLDOWN_TIME)
	e.step(0.22, -e.inward)
	check(e.state == "warn", "approaching after a missed window starts another warning")
	e.step(0.15, e.inward.orthogonal())
	finish_phase(e, e.WARN_TIME)
	finish_phase(e, e.JET_TIME)
	check(e.hits == 1 and e.pulse(e.bee.direction_to(e.shore)), "a successful retry gets exactly one pearl")

func verify_timestep() -> void:
	var single := Encounter.new()
	var split := Encounter.new()
	approach(single)
	approach(split)
	single.step(1.68, Vector2.ZERO)
	for i in 168: split.step(0.01, Vector2.ZERO)
	check(single.state == split.state and single.state == "open" and absf(single.phase_time - split.phase_time) < 0.0001,
		"long updates carry elapsed time through warning, water and opening")
	check(single.hits == 1 and split.hits == 1 and single.bee.distance_to(split.bee) < 0.01, "coarse and fine updates both see swept water contact")

func _initialize() -> void:
	verify_site()
	verify_dodge_and_reward()
	verify_hit_and_retry()
	verify_timestep()
	print("Pond pearl encounter: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
