extends SceneTree

const Field = preload("res://pond_beaver/field.gd")
const Regular = preload("res://region_game/field.gd")
const Trial = preload("res://pond_beaver/trial.tscn")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func key(game, code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	game._input(event)

func ticks(game, count: int) -> void:
	for i in count: game._physics_process(1.0/60.0)

func approach_bank(game) -> void:
	key(game,KEY_DOWN,true)
	ticks(game,24)
	key(game,KEY_DOWN,false)
	ticks(game,5)

func wait_open(game) -> void:
	for i in 500:
		if game.field.beaver.state=="open": return
		ticks(game,1)

func tap(game,code: Key) -> void:
	key(game,code,true)
	ticks(game,1)
	key(game,code,false)

func _run() -> void:
	var game = Trial.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var ordinary = Regular.new()
	ordinary.configure("pond",0,1)
	expect(ordinary.guards[Field.BEAVER_SLOT].name_text()=="小蚊","ordinary demo still has its mosquito")
	var f = game.field
	var b = f.beaver
	expect(b.name_text()=="河狸" and f.guards[Field.BEAVER_SLOT]==b,"one actual regional guard replaced")
	for i in ordinary.flowers.size():
		if i==b.flower: continue
		expect(f.flowers[i].p==ordinary.flowers[i].p,"unchanged neighbouring site "+str(i))
	expect(f.Layout.walkable(f.layout,b.anchor,f.BODY),"flower remains accessible")
	var before: Vector2 = b.position()
	ticks(game,62)
	expect(before.distance_to(b.position())>40,"beaver approaches without waiting for input")
	tap(game,KEY_Q)
	expect(f.woodchips==0,"early Q cannot give a chip")
	wait_open(game)
	expect(not f.chip_ready(),"starting position is outside the first window")
	tap(game,KEY_Q)
	expect(f.woodchips==0,"distant Q cannot collect")
	approach_bank(game)
	expect(f.chip_ready() and "扇下木片" in game.get_node("%Hint").text,"keyboard approach reveals a truthful prompt")
	var hit_tip: Vector2 = b.branch_tip()
	var hit_body: Vector2 = b.position()
	f.face = Vector2.UP # The player can turn away after getting into position.
	tap(game,KEY_Q)
	expect(f.woodchips==1 and not b.has_chip,"one keyboard Q immediately banks exactly one chip")
	expect(b.state=="leave" and b.time<0.02,"contact immediately starts withdrawing the bare branch")
	expect(b.position().distance_to(hit_body)<2 and b.branch_tip().distance_to(hit_tip)<2,"no teleport on the reward frame")
	expect("入包" in game.get_node("%Hint").text,"success is immediately visible")
	var last_tip: Vector2 = b.branch_tip()
	var last_body: Vector2 = b.position()
	var tip_skip := 0.0
	var body_skip := 0.0
	for i in 350:
		ticks(game,1)
		tip_skip = maxf(tip_skip,b.branch_tip().distance_to(last_tip))
		body_skip = maxf(body_skip,b.position().distance_to(last_body))
		last_tip = b.branch_tip()
		last_body = b.position()
	expect(b.state=="swim" and body_skip<6 and tip_skip<14,"smooth body and branch through the turn and next pass")
	expect(game.model.materials.fiber==0 and f.material_count==0,"practice chip does not become a scale")
	approach_bank(game)
	tap(game,KEY_Q)
	ticks(game,520)
	tap(game,KEY_Q)
	expect(f.woodchips==1,"moving away, repeats and a subsequent pass do not duplicate a chip")
	tap(game,KEY_R)
	expect(game.field.woodchips==0 and game.field.beaver.has_chip,"R starts a fresh flight")
	f = game.field
	b = f.beaver
	f.p=b.anchor
	ticks(game,260)
	expect(f.events.any(func(e): return e.kind=="guard_contact"),"standing in the actual branch sweep makes contact")
	game.restart()
	f=game.field
	b=f.beaver
	approach_bank(game)
	wait_open(game)
	expect(not f.events.any(func(e): return e.kind=="guard_contact"),"side approach clears the moving branch")
	var wrong_target := InputEventMouseButton.new()
	wrong_target.button_index = MOUSE_BUTTON_RIGHT
	wrong_target.pressed = true
	wrong_target.position=(f.p+Vector2(140,-140)-game.model.camera_offset)*f.RegionalLayout.FIELD_ZOOM
	game._input(wrong_target)
	ticks(game,1)
	expect(f.woodchips==0,"a pointer shot away from the shaving misses")
	tap(game,KEY_Q)
	expect(f.woodchips==1,"a missed shot does not suppress the ready keyboard prompt")
	game.restart()
	f=game.field
	var alt: Dictionary=f.flowers[12]
	key(game,KEY_RIGHT,true)
	ticks(game,36)
	key(game,KEY_RIGHT,false)
	key(game,KEY_E,true)
	ticks(game,130)
	key(game,KEY_E,false)
	expect(game.model.cargo.blue>=1 and alt.stock==0,"a neighbouring flower yields blue nectar by the real held-E path")
	expect(f.woodchips==0,"bypassing the encounter does not award material")
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	print("pond beaver trial: ",checks-failures,"/",checks)
	quit(1 if failures else 0)
