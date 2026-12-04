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
const FLAP_RANGE := 140.0
const CONTACT_RADIUS := 29.0
const CHOOSE_DISTANCE := 143.0
const DEN_REST := 0.72
const RETURN_SPEED := 244.0

var bee: Vector2
var facing: Vector2
var mouse: Vector2
var mouse_direction: Vector2
var mouse_speed: float
var mouse_visible: bool
var mouse_action: String
var mouse_carrying: bool:
	get: return mouse_action == "outbound"
var state: String:
	get: return "carry" if mouse_carrying else "between"
var branch: String
var successes: int
var escapes: int
var trip: int
var _distance := 0.0
var _rest := 0.0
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
	trip = 0
	_begin_trip()

func _begin_trip() -> void:
	trip += 1
	branch = ""
	mouse = START
	mouse_direction = START.direction_to(FORK)
	mouse_visible = true
	mouse_speed = CARRY_SPEED
	mouse_action = "outbound"
	_distance = 0.0
	_rest = 0.0

func route_points() -> PackedVector2Array:
	if branch.is_empty(): return PackedVector2Array()
	return _curve().get_baked_points()

func _curve() -> Curve2D:
	# An early interception leaves the lower trail available for the empty-handed return.
	return _upper if branch == "upper" else _lower

func _choose_branch() -> void:
	var side := bee.y - mouse.y
	if bee.distance_to(mouse) <= 345.0 and absf(side) > 9.0:
		branch = "upper" if side > 0.0 else "lower"
	else:
		branch = "upper" if trip % 2 == 1 else "lower"

func flap_ready() -> bool:
	if not mouse_carrying: return false
	var distance := bee.distance_to(mouse)
	return distance <= CONTACT_RADIUS or (distance <= FLAP_RANGE and mouse_direction.dot(mouse.direction_to(bee)) >= 0.10)

func target_direction() -> Vector2:
	if flap_ready():
		var towards := bee.direction_to(mouse)
		if not towards.is_zero_approx(): return towards
	return facing.normalized() if facing.is_finite() and not facing.is_zero_approx() else Vector2.LEFT

func flap(aim: Vector2) -> bool:
	if not aim.is_finite() or aim.is_zero_approx() or not flap_ready(): return false
	var towards := bee.direction_to(mouse)
	if not towards.is_zero_approx() and aim.normalized().dot(towards) < 0.55: return false
	successes += 1
	mouse_action = "flee"
	mouse_speed = FLEE_SPEED
	return true

func step(dt: float, motion: Vector2) -> void:
	if not is_finite(dt) or dt <= 0.0: return
	var steer := motion.limit_length() if motion.is_finite() else Vector2.ZERO
	if not steer.is_zero_approx(): facing = steer.normalized()
	var remaining := dt
	while remaining > 0.0:
		var slice := minf(remaining, 1.0 / 60.0)
		bee = (bee + steer * BEE_SPEED * slice).clamp(FLIGHT.position, FLIGHT.end)
		_run(slice)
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
				_enter_den()
		"flee":
			mouse_direction = mouse.direction_to(DEN)
			mouse = mouse.move_toward(DEN, mouse_speed * dt)
			if mouse == DEN: _enter_den()
		"rest":
			_rest += dt
			if _rest < DEN_REST: return
			mouse_visible = true
			mouse_action = "return"
			mouse_speed = RETURN_SPEED
			_distance = START.distance_to(FORK) + _curve().get_baked_length()
			_on_route(_distance, -1.0)
		"return":
			_distance = maxf(0.0, _distance - mouse_speed * dt)
			_on_route(_distance, -1.0)
			if _distance <= 0.0: _begin_trip()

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
