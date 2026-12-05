extends Node2D
## A single practice flight in the existing regional pond. State is session-only.
const RegionalModel = preload("res://region_game/model.gd")
const Bindings = preload("res://region_game/control_bindings.gd")
const TrialField = preload("res://pond_beaver/field.gd")
const TrialView = preload("res://pond_beaver/view.gd")

var bindings := Bindings.new()
var model := RegionalModel.new()
var field: TrialField
var world: TrialView
var held := {}
var stick := Vector2.ZERO
var input_device := "key"
var pulse_requested := false
var pulse_with_pointer := false
var pointer := Vector2.ZERO
var paused := false
var closing := false
var notice := ""
var notice_left := 0.0
@onready var sound = $Sound

func _ready() -> void:
	get_tree().auto_accept_quit = false
	# The trial may share a source checkout. Read preferences without writing a game or settings file.
	bindings.load_from(bindings.path)
	%Replay.pressed.connect(restart)
	sound.set_honey_context("pond","play")
	restart()

func restart() -> void:
	held.clear()
	stick = Vector2.ZERO
	pulse_requested = false
	paused = false
	notice = ""
	notice_left = 0
	model = RegionalModel.new()
	field = TrialField.new()
	field.configure_trial()
	model.field = field
	model.trip_index = 1
	model.area = "pond"
	model.phase = "field"
	model._sync_field()
	model.update_camera()
	if world != null:
		remove_child(world)
		world.queue_free()
	world = TrialView.new()
	world.model = model
	world.area_key = "pond"
	add_child(world)
	move_child(world,0)
	_refresh()

func action_label(action: String) -> String:
	return bindings.label(action,"pad" if input_device=="pad" else "mouse" if input_device=="mouse" and action in ["pulse","interact"] else "key")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		held.clear()
		stick = Vector2.ZERO
		pulse_requested = false
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and not closing:
		closing = true
		get_tree().create_timer(0.3).timeout.connect(get_tree().quit)
		queue_free()

func _input(event: InputEvent) -> void:
	if not is_node_ready(): return
	if event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_LEFT_X: stick.x=event.axis_value
		elif event.axis==JOY_AXIS_LEFT_Y: stick.y=event.axis_value
		if stick.length()>0.22: input_device="pad"
		return
	if event is InputEventMouseMotion:
		pointer = event.position
		return
	var slot := Bindings.slot_for(event)
	if slot.is_empty() or event.is_echo(): return
	var code := Bindings.code_for(event)
	var action := bindings.action_for(slot,code)
	var source := "%s:%s:%s" % [slot,event.device,code]
	if not event.is_pressed():
		held.erase(source)
		return
	if slot=="mouse":
		pointer = event.position
		if %Replay.get_global_rect().has_point(pointer): return
	input_device = slot
	if action=="pause":
		paused = not paused
		held.clear()
		stick = Vector2.ZERO
		pulse_requested = false
		world.presentation_active = not paused
	elif action=="mute":
		var bus := AudioServer.get_bus_index("Master")
		AudioServer.set_bus_mute(bus,not AudioServer.is_bus_mute(bus))
	elif action=="pulse" and not paused:
		pulse_requested = true
		pulse_with_pointer = slot=="mouse"
	elif not action.is_empty() and not paused:
		held[source] = action
	elif event is InputEventKey and code==KEY_R:
		restart()
	_refresh()

func _physics_process(delta: float) -> void:
	if paused or closing or field.phase!="active" or model.field==null: return
	var actions := held.values()
	var motion := Vector2(int("right" in actions)-int("left" in actions),int("down" in actions)-int("up" in actions))
	if stick.length()>0.22: motion+=stick
	var aim := field.face
	if pulse_requested and pulse_with_pointer: aim = field.p.direction_to(model.screen_to_field(pointer))
	elif pulse_requested and field.chip_ready(): aim = Vector2.ZERO
	var gathering := "interact" in actions
	world.collecting = gathering
	world.aim_direction = aim
	model.step(delta,motion.limit_length(),gathering,"dash" in actions,pulse_requested,aim)
	pulse_requested = false
	notice_left = maxf(0,notice_left-delta)
	for event in model.events:
		match event.kind:
			"woodchip":
				world.chip_from = event.pos
				world.chip_age = 0
				notice="木片已入包　+1"
				notice_left=1.3
				sound.play_event("fiber")
			"guard_contact":
				notice="枝梢扫到了，向旁边飞开" if event.amount==field.beaver.flower else "被蝴蝶撞开了"
				notice_left=0.8
				sound.play_event("hurt")
			"pulse", "pulse_empty", "harvest", "material", "full":
				world.nectar_event(event)
				sound.play_event(event.type if event.kind=="material" else event.kind)
	model.events.clear()
	_refresh()

func _refresh() -> void:
	%Wallet.text = "木片　%d　　蓝花蜜　%d" % [field.woodchips,model.cargo.blue]
	%Controls.text = "%s飞行　%s 振翅　按住 %s 采蜜" % [
		"摇杆" if input_device=="pad" else "WASD／方向键" if bindings.mapping.key.up==Bindings.DEFAULTS.key.up and bindings.mapping.key.down==Bindings.DEFAULTS.key.down and bindings.mapping.key.left==Bindings.DEFAULTS.key.left and bindings.mapping.key.right==Bindings.DEFAULTS.key.right else "／".join([action_label("up"),action_label("left"),action_label("down"),action_label("right")]),
		action_label("pulse"),action_label("interact")]
	if paused: %Hint.text = "已暂停 · 按 %s 继续" % action_label("pause")
	elif field.phase=="exhausted" or model.field==null: %Hint.text = "这一趟结束了 · 可再试一次"
	elif field.phase=="returned": %Hint.text = "已飞回入口 · 可再试一次"
	elif notice_left>0: %Hint.text = notice
	elif not field.beaver.has_chip: %Hint.text = "木片收好了，可以去采蓝花蜜"
	elif field.chip_ready(): %Hint.text = "木片翘起来了 · 按 %s 扇下木片" % action_label("pulse")
	elif field.beaver.state=="open": %Hint.text = "飞近竖起的枝梢，趁木片翘起时振翅"
	elif field.beaver.state=="warn" or field.beaver.state=="sweep": %Hint.text = "柳枝要扫过蓝花了，往旁边让一让"
	elif field.beaver.state=="leave": %Hint.text = "河狸游回去了，下一趟还能试"
	else: %Hint.text = "飞近水边的蓝花，留意河狸叼着的柳枝"
