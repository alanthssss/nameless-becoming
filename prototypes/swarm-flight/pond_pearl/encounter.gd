extends RefCounted
## One repeatable encounter on the existing pond shore. All positions are in world space.

const Map = preload("res://region_game/layout.gd")
const Coast = preload("res://region_greybox/layout.gd")
const NOTICE_RADIUS := 175.0
const PULSE_RADIUS := 150.0
const SPEED := 230.0
const WARN_TIME := 0.82
const JET_TIME := 0.48
const OPEN_TIME := 1.85
const COOLDOWN_TIME := 0.85
const JET_LENGTH := 220.0
const JET_STREAK := 46.0
const JET_WIDTH := 12.0
const HIT_FLASH_TIME := 0.35
const HIT_PUSH := 38.0
const MAX_STEP := 1.0 / 30.0
const REFERENCE := Vector2(396, 356) / Vector2(780, 451)

var layout: Dictionary
var shore: Vector2
var inward: Vector2
var shell_center: Vector2
var bee: Vector2
var facing: Vector2
var state := "idle"
var phase_time := 0.0
var jet_direction: Vector2
var hit_flash := 0.0
var hits := 0
var pearls := 0
var _jet_hit := false

func _init() -> void:
	layout = Map.build("pond")
	var coast: PackedVector2Array = layout.coast
	var reference := Map.PLATE.position + REFERENCE * Map.PLATE.size
	var nearest := INF
	for i in coast.size():
		var a := coast[i]
		var b := coast[(i + 1) % coast.size()]
		var point := Geometry2D.get_closest_point_to_segment(reference, a, b)
		var distance := reference.distance_squared_to(point)
		if distance < nearest:
			nearest = distance
			shore = point
			inward = a.direction_to(b).orthogonal()
	if not Coast.walkable(layout, shore + inward * 4.0, 0.0):
		inward = -inward
	shell_center = shore - inward * 14.0
	reset()

func reset() -> void:
	# Start beyond sensing range and keep the approach on the same legal bank.
	bee = Coast.move(layout, shore + inward * 24.0, inward * 195.0)
	facing = -inward
	jet_direction = inward
	state = "idle"
	phase_time = 0.0
	hit_flash = 0.0
	hits = 0
	pearls = 0
	_jet_hit = false

func jet_tail(at_time: float = phase_time) -> Vector2:
	return shore + jet_direction * (JET_LENGTH - JET_STREAK) * clampf(at_time / JET_TIME, 0, 1)

func jet_tip(at_time: float = phase_time) -> Vector2:
	return jet_tail(at_time) + jet_direction * JET_STREAK

func _clear_approach() -> bool:
	# The lip lies exactly on a boundary. Test the open segment from the bank.
	var slices := ceili(bee.distance_to(shore) / 8.0)
	for i in range(1, slices):
		if not Coast.walkable(layout, bee.lerp(shore, float(i) / slices), 0.0): return false
	return true

func pulse(aim: Vector2) -> bool:
	if state != "open" or bee.distance_to(shore) > PULSE_RADIUS: return false
	if not aim.is_finite() or aim.is_zero_approx(): return false
	if aim.normalized().dot(bee.direction_to(shore)) < 0.5 or not _clear_approach(): return false
	pearls = 1
	state = "done"
	phase_time = 0.0
	return true

func step(dt: float, motion: Vector2) -> void:
	if dt <= 0.0 or not is_finite(dt): return
	var direction := motion.limit_length(1.0) if motion.is_finite() else Vector2.ZERO
	if not direction.is_zero_approx(): facing = direction.normalized()
	var remaining := dt
	while remaining > 0.0:
		if state == "idle" and bee.distance_to(shore) <= NOTICE_RADIUS and _clear_approach():
			jet_direction = shore.direction_to(bee)
			state = "warn"
			phase_time = 0.0
			_jet_hit = false
		var duration := _duration()
		var slice := minf(remaining, MAX_STEP)
		if duration > 0.0: slice = minf(slice, duration - phase_time)
		var previous := bee
		if not direction.is_zero_approx(): bee = Coast.move(layout, bee, direction * SPEED * slice)
		hit_flash = maxf(0.0, hit_flash - slice)
		if state == "jet" and not _jet_hit:
			_check_jet(previous, bee, phase_time, phase_time + slice)
		phase_time += slice
		remaining -= slice
		if duration > 0.0 and phase_time >= duration:
			match state:
				"warn": state = "jet"
				"jet": state = "open"
				"open": state = "cooldown"
				"cooldown": state = "idle"
			phase_time = 0.0

func _duration() -> float:
	match state:
		"warn": return WARN_TIME
		"jet": return JET_TIME
		"open": return OPEN_TIME
		"cooldown": return COOLDOWN_TIME
	return 0.0

func _check_jet(start: Vector2, finish: Vector2, t0: float, t1: float) -> void:
	# In the moving streak's frame, sweep the bee against a stationary capsule.
	var a := start - jet_tail(t0)
	var b := finish - jet_tail(t1)
	var centerline := jet_direction * JET_STREAK
	var closest := Geometry2D.get_closest_points_between_segments(a, b, Vector2.ZERO, centerline)
	var reach := Coast.BODY_RADIUS + JET_WIDTH * 0.5
	if closest[0].distance_squared_to(closest[1]) > reach * reach: return
	_jet_hit = true
	hits += 1
	hit_flash = HIT_FLASH_TIME
	bee = Coast.move(layout, bee, jet_direction * HIT_PUSH)
