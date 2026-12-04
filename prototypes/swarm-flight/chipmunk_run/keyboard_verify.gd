extends SceneTree
## Regression for the catch hint appearing while the bee still faces away after an intercept.

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _key(physical: Key, logical: Key = KEY_NONE) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = physical
		e.keycode = logical
		e.pressed = down
		root.push_input(e, true)

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _run() -> void:
	change_scene_to_file("res://chipmunk_run/trial.tscn")
	await scene_changed
	var game = current_scene
	for control in ["physical Q", "logical Q", "right click"]:
		_key(KEY_R)
		await _frames(33)
		Input.action_press("ui_right")
		await _frames(10)
		Input.action_release("ui_right")
		for i in 90:
			if game.encounter.flap_ready(): break
			await physics_frame
		_check(game.encounter.flap_ready() and game.hint.text.contains("按 Q 振翅"), control + " has matching catch prompt")
		_check(game.encounter.facing.dot(game.encounter.bee.direction_to(game.encounter.mouse)) < 0, "flight ends facing away")
		match control:
			"physical Q": _key(KEY_Q)
			"logical Q": _key(KEY_NONE, KEY_Q)
			"right click":
				var point: Vector2 = game.get_canvas_transform() * game._painted_mouth()
				for down in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_RIGHT
					e.position = point
					e.pressed = down
					root.push_input(e, true)
		_check(game.encounter.successes == 1 and game.wallet.text.ends_with("1"), control + " immediately awards and displays one")
		_key(KEY_Q)
		await _frames(30)
		_check(game.encounter.successes == 1 and game.reward_time > 0.0, "one fruit and visible catch feedback")
	game.queue_free()
	await _frames(4)
	var drain := Time.get_ticks_msec() + 420
	while Time.get_ticks_msec() < drain:
		OS.delay_msec(10)
		await process_frame
	print("Chipmunk catch controls: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
