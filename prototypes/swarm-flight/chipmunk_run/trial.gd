extends Node2D

const Encounter = preload("res://chipmunk_run/encounter.gd")
const BeeArt = preload("res://nectar_ui_art.gd")
const Clearing = preload("res://chipmunk_run/clearing.webp")
const Crouch = preload("res://chipmunk_run/crouch.webp")
const Bound = preload("res://chipmunk_run/bound.webp")
const Acorn = preload("res://chipmunk_run/acorn.webp")
const VIEW := Rect2(0, 0, 1280, 800)
const TUFTS := [Vector2(410, 407), Vector2(575, 323), Vector2(645, 548), Vector2(848, 416)]
const FLAP_TIME := 0.26
const CATCH_TIME := 0.38
const REWARD_TIME := 0.85

var encounter := Encounter.new()
var elapsed := 0.0
var stride := 0.0
var mouse_flying := false
var pointer := Vector2.ZERO
var mouse_controls := false
var closing := false
var pulse_time := 0.0
var pulse_point := Vector2.ZERO
var pulse_direction := Vector2.RIGHT
var reward_time := 0.0
var catch_from := Vector2.ZERO
var note := ""
var note_time := 0.0
var dust: Array[Vector3] = []
var bends := PackedFloat32Array([0, 0, 0, 0])
@onready var sound = $Sound
@onready var hint: Label = %Hint
@onready var controls: Label = %Controls
@onready var wallet: Label = %Wallet

func _ready() -> void:
	get_tree().auto_accept_quit = false
	%Replay.pressed.connect(_restart)
	sound.set_honey_context("meadow", "play")
	_refresh_hud()

func _restart() -> void:
	encounter.reset()
	mouse_flying = false
	stride = 0.0
	pulse_time = 0.0
	reward_time = 0.0
	note_time = 0.0
	dust.clear()
	bends.fill(0)
	_refresh_hud()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		mouse_flying = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()

func _close() -> void:
	if closing: return
	closing = true
	var tree := get_tree()
	tree.create_timer(0.4, true, false, true).timeout.connect(tree.quit)
	queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		mouse_controls = false
	elif event is InputEventMouseButton and event.pressed:
		mouse_controls = true
	if event is InputEventMouseMotion:
		pointer = get_canvas_transform().affine_inverse() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		mouse_flying = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		pointer = get_canvas_transform().affine_inverse() * event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_flying = true
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var target := pointer
			# A click on the painted animal aims at its simulation anchor on the ground.
			if encounter.state == "carry" and _mouse_paint_rect().has_point(pointer):
				target = encounter.mouse
			_flap(encounter.bee.direction_to(target))
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q or event.physical_keycode == KEY_Q:
			_flap(encounter.target_direction())
			get_viewport().set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_R: _restart()
			KEY_ESCAPE: _close()

func _motion() -> Vector2:
	var steer := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	steer += Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	if mouse_flying and steer.is_zero_approx():
		steer = (pointer - encounter.bee) / 18.0
	return steer.limit_length()

func _flap(aim: Vector2) -> void:
	# A recent empty swing must not suppress an input after the catch prompt appears.
	if pulse_time > 0.0 and not encounter.flap_ready(): return
	var origin := _painted_mouth()
	pulse_direction = encounter.facing if aim.is_zero_approx() else aim.normalized()
	pulse_point = encounter.bee + Vector2(0, -14)
	pulse_time = FLAP_TIME
	encounter.facing = pulse_direction
	if encounter.flap(pulse_direction):
		catch_from = origin
		reward_time = REWARD_TIME
		sound.play_event("harvest")
		_note("橡果已入包　+1", 0.9)
	else:
		sound.play_event("pulse_empty")
		if encounter.state == "carry":
			_note("再飞近一点，从侧前方拦住它", 0.8)
	_refresh_hud()
	queue_redraw()

func _note(message: String, seconds: float) -> void:
	note = message
	note_time = seconds

func _physics_process(dt: float) -> void:
	var old_branch := encounter.branch
	var old_escape := encounter.escapes
	var old_trip := encounter.trip
	encounter.step(dt, _motion())
	elapsed += dt
	pulse_time = maxf(0.0, pulse_time - dt)
	note_time = maxf(0.0, note_time - dt)
	reward_time = maxf(0.0, reward_time - dt)
	var next_stride := stride + encounter.mouse_speed * dt / 48.0
	if encounter.mouse_visible and floori(next_stride) > floori(stride):
		dust.append(Vector3(encounter.mouse.x, encounter.mouse.y - 1, elapsed))
	stride = next_stride
	while not dust.is_empty() and elapsed - dust.front().z > 0.38:
		dust.pop_front()
	for i in TUFTS.size():
		var foot: Vector2 = TUFTS[i]
		var push := 0.0
		if encounter.mouse_visible:
			push += encounter.mouse_direction.x * clampf(1.0 - foot.distance_to(encounter.mouse) / 78.0, 0, 1)
		var breeze := foot - encounter.bee
		push += clampf(breeze.x / 26.0, -1, 1) * clampf(1.0 - breeze.length() / 64.0, 0, 1)
		bends[i] = lerpf(bends[i], clampf(push, -1, 1), 1.0 - exp(-dt * 9.0))
	if old_branch.is_empty() and not encounter.branch.is_empty():
		sound.play_event("fiber")
	if old_escape < encounter.escapes:
		_note("它把橡果藏进根洞了", 1.3)
	if old_trip != encounter.trip: note_time = 0
	_refresh_hud()
	queue_redraw()

func _refresh_hud() -> void:
	wallet.text = "橡果　%d" % encounter.successes
	controls.text = "按住左键飞行　右键振翅" if mouse_controls else "WASD／方向键飞行　Q 振翅"
	if encounter.flap_ready():
		hint.text = "现在点右键振翅" if mouse_controls else "现在按 Q 振翅"
	elif note_time > 0.0:
		hint.text = note
	elif encounter.state == "carry":
		if encounter.branch == "upper":
			hint.text = "它往上绕了，抄到它前面"
		elif encounter.branch == "lower":
			hint.text = "它往下绕了，抄到它前面"
		else:
			hint.text = "飞到它侧前方，振翅就能收下橡果"
	elif encounter.mouse_action == "return":
		hint.text = "它回落叶堆找下一颗了"
	else:
		hint.text = "看，树根边又有动静了"

func _draw() -> void:
	draw_texture_rect(Clearing, VIEW, false)
	for i in TUFTS.size(): _draw_tuft(TUFTS[i], bends[i], i)
	for step in dust:
		var t := (elapsed - step.z) / 0.38
		var foot := Vector2(step.x, step.y)
		draw_circle(foot + Vector2(-4, -7)*t, 2.8-t, Color(0.61, 0.45, 0.16, (1-t)*0.44), true, -1, true)
		draw_circle(foot + Vector2(3, -10)*t, 2.1-t, Color(0.85, 0.70, 0.31, (1-t)*0.48), true, -1, true)
	if encounter.mouse_visible: _draw_runner()
	_draw_bee()
	if pulse_time > 0.0:
		var t := 1.0 - pulse_time / FLAP_TIME
		var pos := pulse_point + pulse_direction * (14.0 + 72.0*t)
		draw_arc(pos, 12 + 12*t, pulse_direction.angle() - 0.85, pulse_direction.angle() + 0.85,
			18, Color(1, 0.94, 0.70, 1-t), 3.2, true)
	if reward_time > 0.0:
		var catch_age := REWARD_TIME - reward_time
		if catch_age < CATCH_TIME:
			var t := catch_age / CATCH_TIME
			var target := encounter.bee + Vector2(0, -14)
			var low_point := catch_from + Vector2(0, 17)
			var spot: Vector2
			if t < 0.30:
				spot = catch_from.lerp(low_point, pow(t / 0.30, 2))
			else:
				var flight := smoothstep(0.30, 1.0, t)
				spot = low_point.lerp(target, flight) + Vector2(0, -sin(PI * flight) * 9)
			var span := Vector2(20, 24) * lerpf(1.0, 0.55, t)
			draw_texture_rect(Acorn, Rect2(spot-span*0.5, span), false)
		var age := 1.0 - reward_time / REWARD_TIME
		var base := encounter.bee + Vector2(13, -34 - 23*age)
		draw_string_outline(ThemeDB.fallback_font, base, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1,
			24, 4, Color(0.2, 0.19, 0.1, 1.0-age))
		draw_string(ThemeDB.fallback_font, base, "+1", HORIZONTAL_ALIGNMENT_LEFT, -1,
			24, Color(1, 0.97, 0.75, 1.0-age))

func _draw_tuft(foot: Vector2, bend: float, patch: int) -> void:
	for blade in 6:
		var index := float(blade)
		var root := foot + Vector2((index-2.5)*3.7, sin(index*4.0)*2.0)
		var wind := sin(elapsed*1.7 + patch + index*0.35)*1.4
		var tip := root + Vector2((index-2.5)*4.0 + wind + bend*14, -12 - fmod(index*7, 13))
		var mid := root.lerp(tip, 0.54) + Vector2(-1.5, -2.4)
		draw_colored_polygon(PackedVector2Array([root-Vector2(1.3,0), mid-Vector2(1.4,0), tip, mid+Vector2(1.4,0), root+Vector2(1.3,0)]),
			Color("85933b") if blade % 2 else Color("697d32"))

func _den_scale() -> float:
	return lerpf(0.36, 1.0, smoothstep(3, 76, encounter.mouse.distance_to(Encounter.DEN)))

func _runner_transform() -> Transform2D:
	var phase := fposmod(stride, 1.0)
	var hop := sin(PI*phase) * 6.5
	var direction := encounter.mouse_direction
	var side := -1.0 if direction.x < 0 else 1.0
	var angle := clampf(direction.y * side * 0.22, -0.19, 0.19)
	return Transform2D(angle, Vector2(side, 1) * _den_scale(), 0.0, encounter.mouse + Vector2(0, -hop))

func _body_rect() -> Rect2:
	if fposmod(stride, 1.0) < 0.48:
		return Rect2(-84, -69, 129, 69)
	return Rect2(-100, -62, 150, 62)

func _mouse_paint_rect() -> Rect2:
	return _runner_transform() * _body_rect()

func _painted_mouth() -> Vector2:
	var rect := _body_rect()
	return _runner_transform() * (rect.position + rect.size * Vector2(0.95, 0.60))

func _shadow(at: Vector2, width: float, height: float, opacity: float) -> void:
	draw_set_transform(at, 0, Vector2(width, height))
	draw_circle(Vector2.ZERO, 1.0, Color(0.17, 0.16, 0.075, opacity), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func _draw_runner() -> void:
	var alpha := smoothstep(0, 28, encounter.mouse.distance_to(Encounter.DEN))
	_shadow(encounter.mouse, 34*_den_scale(), 7*_den_scale(), 0.28*alpha)
	draw_set_transform_matrix(_runner_transform())
	var texture := Crouch if fposmod(stride, 1.0) < 0.48 else Bound
	draw_texture_rect(texture, _body_rect(), false, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)
	if encounter.mouse_carrying:
		var mouth := _painted_mouth()
		var span := Vector2(21, 25) * _den_scale()
		draw_texture_rect(Acorn, Rect2(mouth - span*0.42, span), false, Color(1,1,1,alpha))
		if encounter.flap_ready():
			draw_arc(mouth, 20, -1.1, 1.1, 16, Color("fff0b5"), 2.5, true)

func _draw_bee() -> void:
	_shadow(encounter.bee+Vector2(0,5), 16, 3.6, 0.23)
	var hover := sin(elapsed*6.0)*2.0
	var side := -1.0 if encounter.facing.x < 0 else 1.0
	draw_set_transform(encounter.bee + Vector2(0,-14+hover), 0, Vector2(side,1))
	BeeArt.painted_bee(self, Rect2(-30,-30,60,60), 0.76+0.22*sin(elapsed*34))
	draw_set_transform(Vector2.ZERO)
