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
		if e.mouse.x > Run.FORK.x + 80 and e.flap_ready(): return true
		if e.trip != trip or e.state != "carry": break
	return false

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

func verify_direct_interception() -> void:
	var original := Run.new()
	original.step(1.12, Vector2.ZERO)
	check(original.mouse.x < Run.FORK.x and original.flap_ready() and original.flap(original.target_direction()),
		"standing 65px ahead before the fork gives the advertised first-flap catch")
	check(original.successes == 1 and original.mouse_action == "flee" and not original.mouse_carrying,
		"direct interception immediately scores and the chipmunk flees empty")
	check(not original.flap(original.target_direction()) and original.successes == 1, "a second action cannot duplicate the catch")

	var passed := Run.new()
	passed.step(0.20, Vector2.RIGHT)
	passed.step(1.21, Vector2.ZERO)
	check(passed.flap_ready() and not passed.flap(passed.facing),
		"at the old 84px reproduction a deliberately wrong directional flap still misses")
	check(passed.target_direction().dot(passed.facing) < -0.9 and passed.flap(passed.target_direction()) and passed.successes == 1,
		"the Q target turns back toward the carrier on the very first aimed action")

	var early := Run.new()
	early.step(0.36, Vector2.LEFT)
	check(early.branch.is_empty() and early.flap(early.target_direction()), "interception is available before any branch was chosen")
	var visible_return := false
	var last := early.mouse
	var max_jump := 0.0
	for i in 1080:
		early.step(FRAME, Vector2.ZERO)
		max_jump = maxf(max_jump, early.mouse.distance_to(last))
		last = early.mouse
		if early.mouse_action == "return" and early.mouse_visible and early.mouse_direction.x < 0: visible_return = true
		if early.trip == 2: break
	check(visible_return and max_jump < 6.0 and early.trip == 2 and early.branch.is_empty(),
		"after an uncommitted early catch the animal visibly runs back and starts another trip")
	check(early.successes == 1 and early.escapes == 0, "an early catch has exactly one outcome across the trip transition")

func runner_at(offset: float, heading := Vector2.RIGHT):
	# Exact boundary fixtures augment the ordinary-input routes above and below.
	var e := Run.new()
	e.mouse = Vector2(600, 400)
	e.mouse_direction = heading
	e.bee = e.mouse + heading * offset
	return e

func verify_reach() -> void:
	for heading: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		for distance: float in [30.0, 100.0, 100.1, 120.0, 140.0]:
			var e = runner_at(distance, heading)
			check(e.flap_ready() and e.target_direction() == -heading and e.flap(-heading) and
				e.successes == 1 and not e.mouse_carrying, "from either side, every in-range aimed hit immediately banks one acorn")
			check(not e.flap(-heading) and e.successes == 1, "repeat flaps on the empty runner never score")
		var far = runner_at(140.1, heading)
		check(not far.flap_ready() and not far.flap(-heading), "just outside the full 140px range misses")
		var touching = runner_at(-29.0, heading)
		check(touching.flap_ready() and touching.flap(heading) and touching.successes == 1, "contact from behind also catches the acorn")
		var rear = runner_at(-29.1, heading)
		check(not rear.flap_ready() and not rear.flap(heading), "trailing beyond contact distance misses")
		var flank = runner_at(0, heading)
		flank.bee = flank.mouse + heading * 35.0 + heading.orthogonal() * 108.0
		check(flank.flap(flank.target_direction()) and flank.successes == 1, "a side-front hit beyond 100px is a single-action score")
	var overlap = runner_at(0.0)
	overlap.facing = Vector2.ZERO
	check(overlap.target_direction().is_normalized() and overlap.flap(overlap.target_direction()) and overlap.successes == 1,
		"overlapping sprites with no remembered facing still have a valid Q target")

func verify_flying_intercepts() -> void:
	for upper: bool in [true, false]:
		var e := Run.new()
		check(reach_intercept(e, upper), "ordinary movement can cut ahead after either branch")
		check(not e.flap(e.mouse.direction_to(e.bee)) and e.successes == 0, "aiming away from the animal misses")
		var at := e.mouse
		check(e.flap(e.target_direction()) and e.state == "between" and e.successes == 1,
			"flapping during the chase immediately banks the acorn without a collection step")
		e.step(0.18, Vector2.ZERO)
		check(e.mouse.distance_to(at) > 40 and e.mouse_speed > Run.CARRY_SPEED and not e.mouse_carrying,
			"the empty chipmunk accelerates home while the bee can stay still")
		check(next_trip(e) and e.successes == 1 and e.escapes == 0 and e.mouse_carrying,
			"another acorn appears on its carrier without another movement or press")
		check(reach_intercept(e, not upper) and e.flap(e.target_direction()) and e.successes == 2,
			"normal input on the following trip earns the next acorn exactly once")
		e.reset()
		check(e.trip == 1 and e.successes == 0 and e.escapes == 0, "restart clears the counters")

func verify_misses() -> void:
	var e := Run.new()
	e.step(0.74, Vector2.LEFT)
	var behind := false
	for i in 210:
		e.step(FRAME, steer_to(e, e.mouse - e.mouse_direction * 46.0))
		var offset := e.bee - e.mouse
		if e.mouse.x > Run.FORK.x + 30 and offset.length() > Run.CONTACT_RADIUS + 3.0 and offset.length() < Run.FLAP_RANGE and offset.dot(e.mouse_direction) < -12.0:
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
	check(unattended.successes == 1, "normal input recovers from a previous failure")

func _initialize() -> void:
	verify_routes()
	verify_direct_interception()
	verify_reach()
	verify_flying_intercepts()
	verify_misses()
	print("Chipmunk interception: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
