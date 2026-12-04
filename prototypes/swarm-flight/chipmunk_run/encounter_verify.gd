extends SceneTree

const Run = preload("res://chipmunk_run/encounter.gd")
const FRAME := 1.0 / 60.0
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func steer_to(e, target: Vector2) -> Vector2:
	# Ordinary analogue flight, with no teleports or writes to model state.
	return ((target - e.bee) / (Run.BEE_SPEED * FRAME)).limit_length()

func reach_intercept(e, upper: bool) -> bool:
	# Choose a side, then fly diagonally across the field to a point ahead of the runner.
	var trip: int = e.trip
	var approach := Vector2.DOWN if upper else Vector2.UP
	for i in 150:
		if not e.branch.is_empty(): break
		e.step(FRAME, approach)
	if e.branch.is_empty() or e.trip != trip: return false
	var intercept := Vector2(732, 325) if e.branch == "upper" else Vector2(732, 524)
	for i in 360:
		e.step(FRAME, steer_to(e, intercept))
		if e.flap_ready(): return true
		if e.trip != trip or e.state != "carry": break
	return false

func collect_fruit(e) -> void:
	for i in 360:
		if e.state != "loose": return
		e.step(FRAME, steer_to(e, e.acorn))

func next_trip(e) -> bool:
	var previous: int = e.trip
	for i in 1200:
		e.step(FRAME, Vector2.ZERO)
		if e.trip > previous: return true
	return false

func verify_routes() -> void:
	var upper := Run.new()
	var lower := Run.new()
	check(upper.mouse_visible and upper.mouse_carrying and upper.mouse == Run.START, "starts in sight with an acorn")
	upper.step(0.60, Vector2.DOWN)
	lower.step(0.60, Vector2.UP)
	check(upper.mouse.x > Run.START.x + 90 and upper.branch == "", "already running before the branch decision")
	upper.step(0.32, Vector2.DOWN)
	lower.step(0.32, Vector2.UP)
	check(upper.branch == "upper" and lower.branch == "lower", "approach side changes the chosen branch")
	check(upper.mouse.x < Run.FORK.x - 65 and not upper.route_points().is_empty(), "route is signaled well before the fork")
	var high_y := 0.0
	var low_y := 0.0
	for i in 240:
		upper.step(FRAME, Vector2.UP)
		lower.step(FRAME, Vector2.DOWN)
		if high_y == 0.0 and upper.mouse.x >= 622.0: high_y = upper.mouse.y
		if low_y == 0.0 and lower.mouse.x >= 622.0: low_y = lower.mouse.y
	check(high_y > 0 and low_y - high_y > 245, "upper and lower routes visibly separate in the actual run")
	check(upper.branch == "upper" and lower.branch == "lower", "crossing to the other side cannot change a committed route")
	for e in [upper, lower]:
		var points: PackedVector2Array = e.route_points()
		var gap := INF
		for point in points: gap = minf(gap, point.distance_to(Run.JOIN))
		check(gap < 4.0 and points[-1].distance_to(Run.DEN) < 1.0, "both paths rejoin at the roots and enter the same den")

func verify_interception_and_pickup() -> void:
	for upper: bool in [true, false]:
		var e := Run.new()
		check(reach_intercept(e, upper), "ordinary flight can cut ahead on either branch")
		check(not e.flap(e.mouse.direction_to(e.bee)), "flapping in the opposite direction misses")
		# Briefly steer toward the mouse; the keyboard flap can use exactly this facing.
		e.step(FRAME, e.bee.direction_to(e.mouse))
		var at := e.mouse
		check(e.flap(e.facing) and e.state == "loose" and e.successes == 0, "one aimed flap dislodges the acorn; it is not yet collected")
		var before := e.acorn
		var speed := e.acorn_velocity.length()
		e.step(0.16, Vector2.ZERO)
		check(e.acorn.distance_to(before) > 9 and e.acorn_velocity.length() < speed, "loose fruit rolls and slows on the ground")
		check(e.mouse.distance_to(at) > 35 and e.mouse_speed > Run.CARRY_SPEED and not e.mouse_carrying, "empty chipmunk accelerates toward the den")
		check(not e.flap(e.facing) and e.successes == 0, "repeating the flap cannot score the fruit")
		collect_fruit(e)
		check(e.successes == 1 and e.escapes == 0 and e.state == "between", "closing on the fruit awards one acorn")
		check(next_trip(e) and e.successes == 1 and e.mouse_carrying, "next live trip retains the single earned point")
		e.reset()
		check(e.trip == 1 and e.successes == 0 and e.recoveries == 0 and e.escapes == 0, "restart clears the independent practice scores")

func verify_misses() -> void:
	var e := Run.new()
	e.step(0.74, Vector2.LEFT)
	var behind := false
	for i in 210:
		e.step(FRAME, steer_to(e, e.mouse - e.mouse_direction * 46.0))
		var offset := e.bee - e.mouse
		if e.mouse.x > Run.FORK.x + 30 and offset.length() < Run.FLAP_RANGE and offset.dot(e.mouse_direction) < -12.0:
			behind = true
			break
	check(behind and not e.flap(e.bee.direction_to(e.mouse)), "a nearby bee chasing from behind misses even with the correct aim")
	e.step(0.8, Vector2.UP)
	check(e.bee.distance_to(e.mouse) > Run.FLAP_RANGE and not e.flap(e.bee.direction_to(e.mouse)), "a correctly aimed distant flap misses")
	var unattended := Run.new()
	var saw_return := false
	var worst_jump := 0.0
	var last := unattended.mouse
	for i in 660:
		unattended.step(FRAME, Vector2.ZERO)
		worst_jump = maxf(worst_jump, unattended.mouse.distance_to(last))
		last = unattended.mouse
		saw_return = saw_return or (unattended.mouse_action == "return" and unattended.mouse_visible and unattended.mouse_direction.x < 0)
	check(saw_return and worst_jump < 6.0, "unintercepted carrier reaches the den and visibly runs back without teleporting")
	check(unattended.trip >= 2 and unattended.escapes >= 1 and unattended.successes == 0, "no-input runs advance and never award the bee")
	next_trip(unattended)
	check(reach_intercept(unattended, false) and unattended.flap(unattended.bee.direction_to(unattended.mouse)),
		"the next trip remains playable after a previous escape")
	collect_fruit(unattended)
	check(unattended.successes == 1, "normal input recovers from a previous failure")

func verify_contested_fruit() -> void:
	var e := Run.new()
	check(reach_intercept(e, true) and e.flap(e.bee.direction_to(e.mouse)), "loose fruit available for the return race")
	var saw_rest := false
	var saw_reclaim := false
	var saw_stash := false
	var saw_return := false
	for i in 1100:
		e.step(FRAME, Vector2.ZERO)
		saw_rest = saw_rest or (e.mouse_action == "rest" and e.state == "loose" and not e.mouse_visible)
		saw_reclaim = saw_reclaim or (e.mouse_action == "reclaim" and e.state == "loose" and e.mouse_visible)
		saw_stash = saw_stash or (e.mouse_action == "stash" and e.mouse_carrying and e.escapes == 1)
		saw_return = saw_return or (e.mouse_action == "return" and not e.mouse_carrying)
		if e.trip == 2: break
	check(saw_rest and saw_reclaim, "the chipmunk rests briefly, then emerges to retrieve abandoned fruit")
	check(saw_stash and saw_return and e.recoveries == 1 and e.successes == 0 and e.trip == 2,
		"unclaimed fruit is carried home, followed by a visible empty return and a fresh trip")
	var race := Run.new()
	reach_intercept(race, false)
	race.flap(race.bee.direction_to(race.mouse))
	for i in 500:
		race.step(FRAME, Vector2.ZERO)
		if race.mouse_action == "reclaim": break
	check(race.mouse_action == "reclaim", "bee can wait for the retrieval run")
	collect_fruit(race)
	check(race.successes == 1 and race.recoveries == 0 and race.escapes == 0, "bee reaching the fruit before the returning mouse wins")
	check(Run._touch_time(Vector2(30, 0), Vector2.ZERO, 10) < Run._touch_time(Vector2(40, 0), Vector2.ZERO, 10),
		"simultaneous sweeps are resolved by the earlier contact fraction")

func _initialize() -> void:
	verify_routes()
	verify_interception_and_pickup()
	verify_misses()
	verify_contested_fruit()
	print("Chipmunk interception: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
