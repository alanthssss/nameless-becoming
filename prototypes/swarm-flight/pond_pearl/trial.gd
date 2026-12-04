extends Node2D

const Encounter = preload("res://pond_pearl/encounter.gd")
const Map = preload("res://region_game/layout.gd")
const BeeArt = preload("res://nectar_ui_art.gd")
const Pond = preload("res://art/collection-pond.webp")
const OpenShell = preload("res://pond_pearl/open.webp")
const ClosedShell = preload("res://pond_pearl/closed.webp")
const Pearl = preload("res://pond_pearl/pearl.webp")
# Coordinates on the open sprite. The front mantle fold overlaps the seated pearl.
const PEARL_SEAT_UV := Vector2(0.72, 0.72)
const MANTLE_FRONT_UV := [
	Vector2(0.56, 0.78), Vector2(0.68, 0.77), Vector2(0.77, 0.76),
	Vector2(0.87, 0.735), Vector2(0.87, 0.94), Vector2(0.56, 0.94),
]
const ROLL_SECONDS := 0.55
const PULSE_SECONDS := 0.30
const HELP := {
	"idle": "沿岸飞近那只半开的河蚌",
	"warn": "水纹正朝你聚拢，向旁边飞",
	"jet": "让开这道水线",
	"open": "壳张开了！靠近并朝珍珠振翅",
	"cooldown": "珠子滑回壳里了，留在岸边再试",
	"done": "收到了！河蚌已经合上了壳",
}

var encounter := Encounter.new()
var elapsed := 0.0
var moving := false
var mouse_flying := false
var closing := false
var pulse_left := 0.0
var pulse_origin := Vector2.ZERO
var pulse_direction := Vector2.RIGHT
var pearl_time := 0.0
var pearl_launch_point := Vector2.ZERO
var shell_open := 0.65
var miss_left := 0.0
var miss_text := ""
@onready var camera: Camera2D = $Camera2D
@onready var sound = $Sound
@onready var hint: Label = %Hint
@onready var wallet: Label = %Wallet
@onready var replay: Button = %Replay

func _ready() -> void:
	get_tree().auto_accept_quit = false
	replay.pressed.connect(_restart)
	sound.set_honey_context("pond", "play")
	_update_camera()
	_refresh_hud()

func _restart() -> void:
	encounter.reset()
	mouse_flying = false
	pearl_time = 0.0
	pulse_left = 0.0
	miss_left = 0.0
	shell_open = 0.65
	_update_camera()
	_refresh_hud()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		mouse_flying = false

func _close() -> void:
	if closing: return
	closing = true
	var tree := get_tree()
	tree.create_timer(0.4, true, false, true).timeout.connect(tree.quit)
	queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		mouse_flying = false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			mouse_flying = true
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
			_flap(encounter.bee.direction_to(point))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q: _flap(encounter.facing)
			KEY_R: _restart()
			KEY_ESCAPE: _close()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_X: _flap(encounter.facing)
		if event.button_index == JOY_BUTTON_Y: _restart()

func _motion() -> Vector2:
	var steer := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	steer += Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	for id in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.22:
			steer += stick
			break
	if mouse_flying and steer.is_zero_approx():
		steer = (get_global_mouse_position() - encounter.bee) / 24.0
	return steer.limit_length()

func _physics_process(dt: float) -> void:
	var old_state := encounter.state
	var old_hits := encounter.hits
	var motion := _motion()
	moving = not motion.is_zero_approx()
	encounter.step(dt, motion)
	if encounter.hits > old_hits:
		sound.play_event("hurt")
	elif old_state != encounter.state and encounter.state == "jet":
		sound.play_event("spray")
	if encounter.state == "done": pearl_time = minf(pearl_time + dt, ROLL_SECONDS)
	elapsed += dt
	pulse_left = maxf(0.0, pulse_left - dt)
	miss_left = maxf(0.0, miss_left - dt)
	var openness := 0.65 if encounter.state == "idle" else 1.0 if encounter.state == "open" else 0.0
	shell_open = move_toward(shell_open, openness, dt * 4.5)
	_update_camera()
	_refresh_hud()
	queue_redraw()

func _update_camera() -> void:
	var half_view := get_viewport_rect().size * 0.5 / camera.zoom
	var look := encounter.bee + (encounter.shore - encounter.bee).limit_length(170) * 0.56
	camera.position = look.clamp(Map.PLATE.position + half_view, Map.PLATE.end - half_view)

func _flap(aim: Vector2) -> void:
	if pulse_left > 0.0 or encounter.state == "done": return
	pulse_origin = encounter.bee
	pulse_direction = encounter.facing if aim.is_zero_approx() else aim.normalized()
	encounter.facing = pulse_direction
	pulse_left = PULSE_SECONDS
	if encounter.pulse(pulse_direction):
		pearl_launch_point = _pearl_seat(_open_shell_rect())
		pearl_time = 0.0
		miss_left = 0.0
		sound.play_event("resin")
	else:
		sound.play_event("pulse_empty")
		miss_left = 0.6
		if encounter.state != "open":
			miss_text = "等水线过去，蚌壳才会张开"
		elif encounter.bee.distance_to(encounter.shore) > Encounter.PULSE_RADIUS:
			miss_text = "再靠近壳边一点"
		else:
			miss_text = "把振翅方向对准壳边"
	_refresh_hud()

func _refresh_hud() -> void:
	var caption: String = HELP[encounter.state]
	if encounter.hit_flash > 0.0: caption = "被水花推开了！朝侧面飞"
	elif miss_left > 0.0: caption = miss_text
	hint.text = caption
	wallet.text = "珍珠   %d / 1" % encounter.pearls

func _draw() -> void:
	draw_texture_rect(Pond, Map.PLATE, false)
	_draw_shell()
	if encounter.state == "warn": _draw_warning()
	if encounter.state == "jet": _draw_jet()
	_draw_bee()
	if pulse_left > 0.0: _draw_pulse()
	if encounter.state == "done" and pearl_time < ROLL_SECONDS:
		var t := pearl_time / ROLL_SECONDS
		var start := pearl_launch_point
		var finish := encounter.bee + Vector2(-8, 8)
		var control := start.lerp(finish, .42) + Vector2(0, -54)
		var point := start.lerp(control,t).lerp(control.lerp(finish,t),t)
		_draw_pearl(point, lerpf(15, 10, t))

func _open_shell_rect() -> Rect2:
	var base := encounter.shell_center + Vector2(0, 15)
	var size := Vector2(84, lerpf(41, 68, shell_open))
	return Rect2(base - size * Vector2(0.5, 0.85), size)

func _pearl_seat(shell: Rect2) -> Vector2:
	return shell.position + shell.size * PEARL_SEAT_UV

func _draw_mantle_front(shell: Rect2, opacity: float) -> void:
	var points := PackedVector2Array()
	for uv: Vector2 in MANTLE_FRONT_UV:
		points.append(shell.position + shell.size * uv)
	draw_colored_polygon(points, Color(1, 1, 1, opacity), PackedVector2Array(MANTLE_FRONT_UV), OpenShell)

func _draw_pearl(at: Vector2, diameter: float) -> void:
	var span := Vector2.ONE * diameter
	draw_texture_rect(Pearl, Rect2(at - span * .5, span), false)

func _draw_shell() -> void:
	var base := encounter.shell_center + Vector2(0, 15)
	draw_set_transform(base + Vector2(0, 1), 0.0, Vector2(1.0, 0.26))
	draw_circle(Vector2.ZERO, 36, Color("233d39a0"), true, -1, true)
	for i in 2:
		var t := fposmod(elapsed * .4 + i * .5, 1.0)
		draw_arc(Vector2.ZERO, 40 + t * 14, .12 * PI, .90 * PI, 28, Color(.85, .91, .78, .55 * (1.0-t)), 2.2, true)
	draw_set_transform(Vector2.ZERO)
	var closed_size := Vector2(83, 47)
	var open_rect := _open_shell_rect()
	var blend := smoothstep(0.18, 0.5, shell_open)
	if blend < 1.0:
		draw_texture_rect(ClosedShell, Rect2(base - closed_size * Vector2(.5, .85), closed_size), false)
	if blend > 0.0:
		draw_texture_rect(OpenShell, open_rect, false, Color(1, 1, 1, blend))
		if encounter.state != "done" and shell_open >= 0.4:
			_draw_pearl(_pearl_seat(open_rect), lerpf(9, 15, shell_open))
			_draw_mantle_front(open_rect, blend)

func _draw_warning() -> void:
	var progress := clampf(encounter.phase_time / Encounter.WARN_TIME, 0, 1)
	for i in 3:
		var t := fposmod(progress * 1.45 + i / 3.0, 1.0)
		var axis := encounter.jet_direction
		var crest := encounter.shore + axis * (12 + t * 148)
		draw_arc(crest - axis * 14.0, 14, axis.angle() - .55, axis.angle() + .55, 12,
			Color(.83, .97, 1.0, .88 - t * .28), 2.0, true)

func _draw_jet() -> void:
	var tail := encounter.jet_tail()
	var tip := encounter.jet_tip()
	draw_line(tail, tip, Color("336f82"), Encounter.JET_WIDTH, true)
	draw_line(tail, tip, Color("8ddbe2"), Encounter.JET_WIDTH * .65, true)
	draw_line(tail, tip, Color("ddfbef"), 2.0, true)
	draw_circle(tip, Encounter.JET_WIDTH * .52, Color("b9edf1"), true, -1, true)

func _draw_bee() -> void:
	var hover := sin(elapsed * 5.0) * 1.8
	var side := -1 if encounter.facing.x < 0 else 1
	var tint := Color("d0f5ff") if encounter.hit_flash > 0.0 else Color.WHITE
	draw_set_transform(encounter.bee + Vector2(0, hover), 0, Vector2(side, 1))
	BeeArt.painted_bee(self, Rect2(-27,-27,54,54), .77 + .22 * sin(elapsed * (37 if moving else 25)), tint)
	draw_set_transform(Vector2.ZERO)

func _draw_pulse() -> void:
	var t := 1.0 - pulse_left / PULSE_SECONDS
	var center := pulse_origin + pulse_direction * (12 + t * 90)
	var angle := pulse_direction.angle()
	draw_arc(center, 13 + 15*t, angle - .83, angle + .83, 20, Color(1,.93,.65,1-t), 3.4, true)
