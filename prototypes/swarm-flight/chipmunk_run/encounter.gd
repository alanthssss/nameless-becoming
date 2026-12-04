extends RefCounted
## Positions are world pixels on the 1280 × 800 clearing. The chipmunk is anchored at its feet.
const START := Vector2(190, 406)
const FORK := Vector2(424, 404)
const JOIN := Vector2(878, 402)
const DEN := Vector2(1066, 379)
const BEE_START := Vector2(446, 418)
const FLIGHT := Rect2(90, 215, 1100, 445)
const BEE_SPEED := 345.0
const CARRY_SPEED := 172.0
const FLEE_SPEED := 276.0
const FLAP_RANGE := 100.0
const PICKUP_RADIUS := 29.0
const CHOOSE_DISTANCE := 143.0
const DEN_REST := 0.72
const RETURN_SPEED := 244.0
const RECLAIM_SPEED := 214.0
const MOUSE_PICKUP_RADIUS := 20.0
const ROLL_DRAG := 196.0
const PICKUP_DELAY := 0.24

var bee: Vector2
var facing: Vector2
var mouse: Vector2
var mouse_direction: Vector2
var mouse_speed: float
var mouse_visible: bool
var mouse_action: String
var mouse_carrying: bool:
	get: return mouse_action in ["outbound", "stash"]
var acorn: Vector2
var acorn_velocity: Vector2
var state: String
var branch: String
var successes: int
var escapes: int
var recoveries: int
var trip: int
var _distance := 0.0
var _rest := 0.0
var _loose_time := 0.0
var _upper: Curve2D
var _lower: Curve2D

func _init() -> void:
	_upper = _make_curve(Vector2(622, 294))
	_lower = _make_curve(Vector2(622, 553))
	reset()

func _make_curve(bend: Vector2) -> Curve2D:
	var curve := Curve2D.new()
	curve.bake_interval = 3.0
	curve.add_point(FORK, Vector2.ZERO, Vector2(68, 0))
	curve.add_point(bend, Vector2(-88, 0), Vector2(98, 0))
	curve.add_point(JOIN, Vector2(-102, 12), Vector2(68, -8))
	curve.add_point(DEN, Vector2(-67, 8), Vector2.ZERO)
	return curve

func reset() -> void:
	bee = BEE_START
	facing = Vector2.LEFT
	successes = 0
	escapes = 0
	recoveries = 0
	trip = 0
	_begin_trip()

func _begin_trip() -> void:
	trip += 1
	state = "carry"
	branch = ""
	mouse = START
	mouse_direction = START.direction_to(FORK)
	mouse_visible = true
	mouse_speed = CARRY_SPEED
	mouse_action = "outbound"
	acorn = _mouth()
	acorn_velocity = Vector2.ZERO
	_distance = 0.0
	_rest = 0.0
	_loose_time = 0.0

func _mouth() -> Vector2:
	return mouse + mouse_direction * 22.0 + Vector2(0, -18)

func route_points() -> PackedVector2Array:
	if branch.is_empty(): return PackedVector2Array()
	return _curve().get_baked_points()

func _curve() -> Curve2D:
	return _upper if branch == "upper" else _lower

func _choose_branch() -> void:
	var side := bee.y - mouse.y
	if bee.distance_to(mouse) <= 345.0 and absf(side) > 9.0:
		branch = "upper" if side > 0.0 else "lower"
	else:
		branch = "upper" if trip % 2 == 1 else "lower"

func flap_ready() -> bool:
	if state != "carry" or _distance < START.distance_to(FORK): return false
	var offset := bee - mouse
	var distance := offset.length()
	if distance < 0.01 or distance > FLAP_RANGE: return false
	return mouse_direction.dot(offset / distance) >= 0.10

func flap(aim: Vector2) -> bool:
	if not aim.is_finite() or aim.is_zero_approx() or not flap_ready(): return false
	var unit := aim.normalized()
	if unit.dot(bee.direction_to(mouse)) < 0.55: return false
	state = "loose"
	mouse_speed = FLEE_SPEED
	mouse_action = "flee"
	# Its forward momentum survives the flap. The acorn lands at the runner's feet.
	acorn = mouse + mouse_direction * 22.0
	acorn_velocity = unit * 173.0 + mouse_direction * 54.0 + Vector2(0, 31)
	_loose_time = 0.0
	return true

func step(dt: float, motion: Vector2) -> void:
	if not is_finite(dt) or dt <= 0.0: return
	var steer := motion.limit_length() if motion.is_finite() else Vector2.ZERO
	if not steer.is_zero_approx(): facing = steer.normalized()
	var remaining := dt
	while remaining > 0.0:
		var slice := minf(remaining, 1.0 / 60.0)
		var previous_bee := bee
		var previous_mouse := mouse
		var previous_acorn := acorn
		bee = (bee + steer * BEE_SPEED * slice).clamp(FLIGHT.position, FLIGHT.end)
		_run(slice)
		if state == "loose":
			_roll(slice)
			_claim_loose_fruit(previous_bee, previous_mouse, previous_acorn, slice)
		elif mouse_carrying:
			acorn = _mouth()
		remaining -= slice

func _enter_den() -> void:
	mouse = DEN
	mouse_visible = false
	mouse_speed = 0.0
	mouse_action = "rest"
	_rest = 0.0

func _run(dt: float) -> void:
	match mouse_action:
		"outbound":
			_distance += mouse_speed * dt
			if branch.is_empty() and _distance >= CHOOSE_DISTANCE: _choose_branch()
			if _on_route(_distance, 1.0):
				escapes += 1
				state = "between"
				_enter_den()
		"flee", "stash":
			_toward(DEN, dt)
			if mouse == DEN: _enter_den()
		"rest":
			_rest += dt
			if _rest < DEN_REST: return
			mouse_visible = true
			if state == "loose":
				mouse_action = "reclaim"
				mouse_speed = RECLAIM_SPEED
				mouse_direction = mouse.direction_to(acorn)
			else:
				mouse_action = "return"
				mouse_speed = RETURN_SPEED
				_distance = START.distance_to(FORK) + _curve().get_baked_length()
				acorn = START
				_on_route(_distance, -1.0)
		"reclaim":
			_toward(acorn, dt)
		"return":
			_distance = maxf(0.0, _distance - mouse_speed * dt)
			_on_route(_distance, -1.0)
			if _distance <= 0.0: _begin_trip()

func _toward(target: Vector2, dt: float) -> void:
	var direction := mouse.direction_to(target)
	if not direction.is_zero_approx(): mouse_direction = direction
	mouse = mouse.move_toward(target, mouse_speed * dt)

func _on_route(distance: float, sign_x: float) -> bool:
	var along := distance - START.distance_to(FORK)
	if along < 0.0:
		var heading := START.direction_to(FORK)
		mouse = START + heading * distance
		mouse_direction = heading * sign_x
		return false
	var curve := _curve()
	var length := curve.get_baked_length()
	var at := minf(along, length)
	mouse = curve.sample_baked(at)
	mouse_direction = curve.sample_baked(maxf(at - 2.0, 0.0)).direction_to(
		curve.sample_baked(minf(at + 2.0, length))) * sign_x
	return along >= length

func _roll(dt: float) -> void:
	var speed := acorn_velocity.length()
	if speed <= 0.0: return
	var moving_time := minf(dt, speed / ROLL_DRAG)
	var unit := acorn_velocity / speed
	acorn += unit * (speed * moving_time - 0.5 * ROLL_DRAG * moving_time * moving_time)
	acorn_velocity = unit * maxf(0.0, speed - ROLL_DRAG * dt)

func _claim_loose_fruit(previous_bee: Vector2, previous_mouse: Vector2, previous_acorn: Vector2, dt: float) -> void:
	_loose_time += dt
	if _loose_time < PICKUP_DELAY: return
	var bee_at := _touch_time(previous_bee - previous_acorn, bee - acorn, PICKUP_RADIUS)
	var mouse_at := INF
	if mouse_action == "reclaim":
		mouse_at = _touch_time(previous_mouse - previous_acorn, mouse - acorn, MOUSE_PICKUP_RADIUS)
	if bee_at == INF and mouse_at == INF: return
	state = "between"
	acorn_velocity = Vector2.ZERO
	if bee_at <= mouse_at:
		successes += 1
		if mouse_action == "reclaim":
			mouse_action = "flee"
			mouse_speed = FLEE_SPEED
	else:
		recoveries += 1
		escapes += 1
		mouse_action = "stash"
		mouse_speed = CARRY_SPEED
		mouse_direction = mouse.direction_to(DEN)
		acorn = _mouth()

# Fraction of the step when a relative movement first enters the pickup circle.
static func _touch_time(start: Vector2, finish: Vector2, radius: float) -> float:
	var clearance := start.length_squared() - radius * radius
	if clearance <= 0.0: return 0.0
	var delta := finish - start
	var travel := delta.length_squared()
	var dot := start.dot(delta)
	var discriminant := dot * dot - travel * clearance
	if travel <= 0.000001 or dot >= 0.0 or discriminant < 0.0: return INF
	var at := (-dot - sqrt(discriminant)) / travel
	return at if at <= 1.0 else INF
