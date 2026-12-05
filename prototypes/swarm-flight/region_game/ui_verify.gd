extends SceneTree
const StationEntry = preload("res://region_game/station_entry_probe.gd")
const Scene = preload("res://region_game/main.tscn")
var game
var checks := 0
var failures := 0
var cues: Array[String] = []
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL "+label)
func frames(count: int) -> void:
	for i in count: await process_frame
func tap(code: int) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event,true)
		await frames(2)
	await StationEntry.settle(game)

func pad(button: JoyButton) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		root.push_input(event,true)
		await frames(2)

func map_pointer(view: Control, local: Vector2, button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = view.get_global_transform_with_canvas()*local
	event.button_index = button
	event.pressed = down
	root.push_input(event,true)
	await frames(1)

func map_drag(view: Control, local: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = view.get_global_transform_with_canvas()*local
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)
	await frames(1)

func axis(code: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = code
	event.axis_value = value
	root.push_input(event,true)
	await frames(2)

func check_map_camera() -> void:
	var view = game.ui.growth_map
	var board = game.ui.board
	var starting_wallet: Dictionary = game.model.to_payload()
	for pixels in [Vector2i(960,600),Vector2i(1280,800)]:
		root.size = pixels
		await frames(3)
		await tap(KEY_HOME)
		check(view.clip_contents and is_equal_approx(view.magnification,1.0),"full tree is always available at "+str(pixels))
		var centers_match := true
		for id in board.visible_ids():
			if view._node_at(board.point(id)) != id: centers_match = false
		check(centers_match,"every illustrated cell center selects its own cell at "+str(pixels))
		var detail: Vector2 = game.ui.detail_card.global_position
		var at: Vector2 = view.size*Vector2(.64,.46)
		await map_pointer(view,at,MOUSE_BUTTON_WHEEL_UP,true)
		await map_pointer(view,at,MOUSE_BUTTON_WHEEL_UP,false)
		check(view.magnification>1.0 and (board.position+at*view.magnification).distance_to(at)<1,"wheel preserves map location under pointer")
		await map_pointer(view,at,MOUSE_BUTTON_WHEEL_UP,true)
		await map_pointer(view,at,MOUSE_BUTTON_WHEEL_UP,false)
		var before: Vector2 = board.position
		var empty: Vector2 = view.size*Vector2(.17,.94)
		await map_pointer(view,empty,MOUSE_BUTTON_LEFT,true)
		await map_drag(view,empty+Vector2(48,-38))
		await map_pointer(view,empty+Vector2(48,-38),MOUSE_BUTTON_LEFT,false)
		check(before.distance_to(board.position)>25 and game.ui.detail_card.global_position==detail,"drag pans paper; facing detail stays fixed")
		await tap(KEY_HOME)
		var gather: Vector2 = board.point("gather")
		await map_pointer(view,gather,MOUSE_BUTTON_LEFT,true)
		await map_pointer(view,gather,MOUSE_BUTTON_LEFT,false)
		check(board.selected=="gather","map release selects a cell without paying")
		await tap(KEY_EQUAL)
		await tap(KEY_EQUAL)
		await tap(KEY_EQUAL)
		await tap(KEY_EQUAL)
		for j in 8: await tap(KEY_DOWN)
		await frames(18)
		var focused: Vector2 = board.position+board.point(board.selected)*view.magnification
		check(board.selected!="gather" and Rect2(Vector2.ZERO,view.size).grow(-46).has_point(focused),"zoomed camera follows keyboard selection into readable margin")
		var prior: String = board.selected
		await map_pointer(view,focused,MOUSE_BUTTON_LEFT,true)
		await map_drag(view,focused+Vector2(45,-33))
		await map_pointer(view,focused+Vector2(45,-33),MOUSE_BUTTON_LEFT,false)
		check(board.selected==prior,"dragging an illustration preserves the selection")
		await tap(KEY_0)
		await axis(JOY_AXIS_TRIGGER_RIGHT,.85)
		var triggered: float = view.magnification
		await axis(JOY_AXIS_TRIGGER_RIGHT,.95)
		await axis(JOY_AXIS_TRIGGER_RIGHT,0.0)
		check(triggered>1.0 and is_equal_approx(view.magnification,triggered),"held trigger zooms once")
		before = board.position
		await axis(JOY_AXIS_RIGHT_X,1.0)
		await frames(7)
		await axis(JOY_AXIS_RIGHT_X,0.0)
		check(board.position.x<before.x,"right stick pans the viewport")
		await axis(JOY_AXIS_LEFT_Y,-1.0)
		await axis(JOY_AXIS_LEFT_Y,0.0)
		check(board.selected!=prior,"left stick navigates the nodes")
		await pad(JOY_BUTTON_RIGHT_STICK)
		check(is_equal_approx(view.magnification,1.0) and board.position==Vector2.ZERO,"controller resets full view")
		var pinch := InputEventMagnifyGesture.new()
		pinch.position = view.get_global_transform_with_canvas()*at
		pinch.factor = 1.7
		root.push_input(pinch,true)
		await frames(1)
		before=board.position
		var pan := InputEventPanGesture.new()
		pan.position=pinch.position
		pan.delta=Vector2(-1,1)
		root.push_input(pan,true)
		await frames(1)
		check(is_equal_approx(view.magnification,1.7) and board.position.distance_to(before)>1,"magnify and pan gesture events move the map")
		var remembered: Vector2 = board.position
		var remembered_rank: String = board.inspect_data().id
		await pad(JOY_BUTTON_B)
		await tap(KEY_E)
		check(game.mode=="tree" and board.inspect_data().id==remembered_rank and board.position.is_equal_approx(remembered) and is_equal_approx(view.magnification,1.7),"reopen journal on remembered rank, zoom and pan")
	check(game.model.to_payload()==starting_wallet,"browsing, zoom, drag, back and reopen cannot change the saved purchase state")
	board.select_node("gather")

func check_bookmark_rules() -> void:
	var view = game.ui.growth_map
	var board = game.ui.board
	var original: String = game.saved_path
	var base := original + ".book-test"
	game.close_tree()
	game.saved_path = base
	var file := FileAccess.open(base+".growth-view.json",FileAccess.WRITE)
	file.store_string("{truncated")
	file.close()
	game.open_tree()
	check(view.magnification>=2.75 and board.buttons[board.selected].state=="ready","malformed view opens on an affordable live rank")
	board.select_rank("cascade2")
	view.center_selection(false)
	var position: Vector2 = board.position
	var neighbour := "cascade"
	for id in board.visible_ids():
		var pixel: Vector2 = position+board.point(id)*view.magnification
		if id != "cascade" and Rect2(Vector2.ZERO,view.size).grow(-32).has_point(pixel) and not view._over_detail(view.get_global_transform_with_canvas()*pixel):
			neighbour = id
			break
	var hit: Vector2 = position+board.point(neighbour)*view.magnification
	await map_pointer(view,hit,MOUSE_BUTTON_LEFT,true)
	await map_pointer(view,hit,MOUSE_BUTTON_LEFT,false)
	check(board.selected==neighbour and board.position.is_equal_approx(position),"pointer selects the visible neighbour without shifting the paper")
	var old_motion: bool = board.reduced_motion
	board.reduced_motion = true
	await tap(KEY_DOWN)
	var centered: Vector2 = view._bounded(view.size*.5-board.point(board.selected)*view.magnification)
	check(board.position.is_equal_approx(centered),"direction navigation places the selected skill at the reading point immediately with reduced motion")
	board.reduced_motion = old_motion
	board.select_rank("cascade2")
	view.zoom_at(1.18,view.size*.5)
	view.center_selection(false)
	view._pan(Vector2(14,12))
	var snapshot: Dictionary = view.capture_view()
	game.close_tree()
	file = FileAccess.open(base+".growth-view.json",FileAccess.READ)
	var saved: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	check(saved.cell=="cascade" and saved.rank=="cascade2","separate slot preference records stable cell and rank IDs")
	game.open_tree()
	check(board.inspect_data().id==snapshot.rank and is_equal_approx(view.magnification,snapshot.zoom),"readback restores the selected future rank and chosen zoom")
	var other: Dictionary = saved.duplicate()
	other.zoom = 2.0
	file = FileAccess.open(base+".growth-view.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(other,"",true,true))
	file.close()
	game.close_tree()
	game.open_tree()
	check(view.magnification==2.0,"closing an unchanged book preserves another instance's newer view")
	await tap(KEY_HOME)
	game.close_tree()
	game.open_tree()
	check(view.magnification==1.0 and board.inspect_data().id=="cascade2","explicit full overview remains the next opening view")
	game.close_tree()
	saved.cell="removed-from-catalog"
	file = FileAccess.open(base+".growth-view.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	game.open_tree()
	check(view.magnification>=2.75 and board.entries.has(board.selected),"removed bookmarked skill uses a readable valid starting skill")
	game.close_tree()
	saved.cell="cascade"
	saved.rank="removed-rank"
	file = FileAccess.open(base+".growth-view.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	game.open_tree()
	check(board.selected=="cascade" and board.viewed_index()==0,"removed rank falls back to the bookmarked skill's current rank")
	game.close_tree()
	view.forget_book(base)
	check(not FileAccess.file_exists(base+".growth-view.json"),"clearing a slot removes only its view preference")
	game.saved_path = original
	game.open_tree()
	board.select_node("gather")

func check_catalog_preview() -> void:
	var board = game.ui.board
	var view = game.ui.growth_map
	var saved: Dictionary = game.model.to_payload()
	board.select_node("cascade")
	await tap(KEY_PAGEDOWN)
	var rank: Dictionary = board.inspect_data()
	check(rank.id=="cascade2" and rank.state=="preview" and game.ui.buy_button.disabled and game.ui.bay_button.visible,"late second rank describes its price and opens a demo")
	cues.clear()
	await pad(JOY_BUTTON_A)
	await tap(KEY_ENTER)
	check(cues.is_empty(),"confirming a future entry produces no purchase or refusal cue")
	check(saved==game.model.to_payload(),"confirm never buys an unavailable rank")
	await pad(JOY_BUTTON_X)
	check(board.inspect_data().id=="cascade1","pad switches the fixed detail page to the first rank")
	await tap(KEY_EQUAL)
	await frames(15)
	var at: Vector2 = board.position
	var zoom: float = view.magnification
	await pad(JOY_BUTTON_Y)
	check(game.mode=="growth_preview" and is_instance_valid(game.ui.bay_preview),"the selected cascade opens a native flower bay")
	await tap(KEY_4)
	await tap(KEY_EQUAL)
	await tap(KEY_ESCAPE)
	check(game.mode=="tree" and not is_instance_valid(game.ui.bay_preview),"Escape dismisses only the flower bay")
	check(board.selected=="cascade" and board.inspect_data().id=="cascade1" and at.is_equal_approx(board.position) and is_equal_approx(view.magnification,zoom),"return restores the exact selected rank and camera transform")
	check(saved==game.model.to_payload(),"playing the flower bay leaves the regional progress unchanged")
	check(not cues.has("book_close") and not cues.has("buy"),"browsing the flower bay preserves the open journal sound state")
	await tap(KEY_P)
	await pad(JOY_BUTTON_B)
	check(game.mode=="tree" and not is_instance_valid(game.ui.bay_preview),"keyboard shortcut opens and pad B returns to the same journal")
	await tap(KEY_HOME)
	board.select_node("gather")


func all_text(node: Node) -> String:
	var result: String = node.text if node is Label or node is Button else ""
	for child in node.get_children(): result += all_text(child)
	return result
func check_twin_pickup() -> void:
	# The return-boundary fixture ends with the bee nearly exhausted. Start this
	# HUD check on its own trip so both harvests have sufficient stamina.
	game.restart_game()
	check(game.model.transition_to("pond"), "set up twin pickup trip")
	game._load_world()
	var field = game.model.field
	field.stats.owned.append("twin")
	field.p = field.layout.nodes[1].p
	field.v = Vector2.ZERO
	field.cargo = field.capacity() - 3
	game.model.cargo = {"blue": field.cargo, "rose": 0}
	for expected in [2, 1]:
		for id in [0, 3]:
			var flower: Dictionary = field.flowers[id]
			flower.p = field.p + Vector2(-16 if id == 0 else 16, 2)
			flower.phase = "ripe"
			flower.phase_time = 0.0
			flower.erase("nectar_wait")
			flower.stock = 1
			flower.progress = .99
		game.model._sync_field()
		var before: int = game.model.cargo_total()
		var text_count: int = game.world.harvest_texts.size()
		press_key(KEY_E, true)
		game._process(.05)
		press_key(KEY_E, false)
		check(game.model.cargo_total() == before + expected, "twin harvest only credits free slots")
		var arrival: Dictionary = game.ui.field_hud.pickup_bursts.back()
		check(arrival.badge == "honey" and arrival.units.count("blue") == expected, "only the credited drops travel to the honey jar")
		var marks: Array = game.world.harvest_texts.slice(text_count)
		check(marks.size() == expected, "each credited flower contributes one +1 at its source")
		for mark in marks:
			check(mark.text == "蓝花蜜 +1" and mark.p in [field.flowers[0].p, field.flowers[3].p],
				"flower feedback uses the actual amount and source")
		if marks.size() == 2:
			check(marks[0].p != marks[1].p and marks[0].age == marks[1].age,
				"both flower gains begin together at distinct sources")
	# Exercise presentation capacity without granting a new harvest upgrade.
	game.world.harvest_texts.clear()
	var corner: Vector2 = game.model.camera_offset
	for kind in ["blue", "rose", "fiber", "resin"]:
		var event := {"kind": "harvest" if kind in ["blue", "rose"] else "material", "type": kind, "amount": 1, "pos": corner}
		game.world.nectar_event(event)
	var layout: Array[Rect2] = game.world.pickup_label_layout()
	check(layout.size() == 4, "four simultaneous pickup labels survive a shared source")
	for i in layout.size():
		check(game.world.get_viewport_rect().encloses(layout[i]), "gain label stays on screen")
		for j in i:
			check(not layout[i].intersects(layout[j]), "gain labels at the same corner do not overlap")

func check_guard_reward(kind: String) -> void:
	var field=game.model.field
	var g=field.guards[2]
	var source: Dictionary=field.materials[2]
	var before: int=game.model.materials[kind]
	cues.clear()
	while g.hp>0:
		field.p=g.position()+Vector2(-85,0)
		game.model.step(.05,Vector2.ZERO,false,false,true,field.p.direction_to(g.position()))
	check(game.model.materials[kind]==before+1 and source.taken and not source.dropped,"last hit awards the material before the next UI frame")
	await frames(2)
	var strike_cue := "pulse_strong" if "beat" in field.stats.owned else "pulse"
	check((cues.has(strike_cue) or cues.has(strike_cue+"_counter")) and cues.count(kind)==1,"strike strength and one distinct regional award sound")
	var ring: Dictionary = game.world.pulse_rings.back()
	check(ring.guard_slot==g.slot and ring.damage>0 and ring.power==(2 if "beat" in field.stats.owned else 1),"rendered strike carries the contact and purchased wing power")
	var name_: String=game.ui.notes.PICKUP_NAMES[kind]
	check(game.world.harvest_texts.back().text==name_+" +1" and game.ui.field_hud.pickup_bursts.back().units==[kind],"world and wallet show the same reward")
	field.p=field.layout.nodes[0].p
	field.v=Vector2.ZERO
	await frames(2)

func check_station_entrances() -> void:
	for target in ["shop","tree"]:
		game.model.p = Vector2(250,476) if target == "shop" else Vector2(875,410)
		game.ui.refresh()
		var wallet: Dictionary = game.model.to_payload()
		game.ui.hub_action.pressed.emit()
		check(game.mode == "station_entry" and game.world.station_entry == target, "painted landmark starts its own entrance")
		await frames(6)
		check(game.world.station_progress > 0.0 and not game.ui.shop.visible and not game.ui.tree.visible, "entrance moves before the menu is shown")
		await tap(KEY_ESCAPE)
		check(game.mode == "play" and game.world.station_entry.is_empty() and game.model.to_payload() == wallet, "cancel restores courtyard without a transaction")
		game.reduced_motion = true
		await tap(KEY_E)
		check(game.mode == target, "reduced motion opens the same station immediately")
		await tap(KEY_ESCAPE)
		game.reduced_motion = false

func check_shop_shelves() -> void:
	# Start just outside the left post. Ordinary D input must reveal the action on the upper shelf.
	game.model.p = Vector2(130,330)
	game.ui.refresh()
	var right := InputEventKey.new()
	right.physical_keycode = KEY_D
	right.pressed = true
	root.push_input(right,true)
	await frames(15)
	right.pressed = false
	root.push_input(right,true)
	check(game.ui.hub_action.visible and game.ui.hub_action_kind == "shop", "flying to upper shelf reveals delivery")
	game.model.v = Vector2.ZERO
	for y in [330,372,440,490]:
		for x in [195,310,438]:
			game.model.p = Vector2(x,y)
			game.ui.refresh()
			check(game.ui.hub_action.visible and game.ui.hub_action.text == "交付花蜜", "prompt across shop shelf "+str(game.model.p))
	game.model.p = Vector2(260,330)
	await tap(KEY_E)
	check(game.mode == "shop" and game.ui.sell_button.disabled, "top shelf opens empty shop with E")
	check(cues.back() == "shop_open" and game.sound._music[2].playing and game.sound.SHOP_MUSIC.loop, "opening the counter starts its own loop with a wood tap")
	game.close_shop()
	game.model.cargo.blue = 2
	game.model.p = Vector2(438,372)
	game.ui.refresh()
	game.ui.hub_action.pressed.emit()
	await StationEntry.settle(game)
	check(game.mode == "shop" and not game.ui.sell_button.disabled, "second shelf opens delivery from visible button")
	cues.clear()
	game.save_blocked = true
	game.sell_cargo()
	check(cues.is_empty(), "uncommitted delivery stays silent")
	game.save_blocked = false
	game.sell_cargo()
	game.sell_cargo()
	check(cues == ["sell"], "one committed delivery rings once; empty sale stays quiet")
	check(game.model.coins == 2 and game.model.cargo_total() == 0, "delivery credits carried honey once")
	game.close_shop()
	check(cues.back() == "shop_close","leaving the shop closes the drawer")
	for point in [Vector2(310,240),Vector2(540,390),Vector2(130,480)]:
		game.model.p = point
		game.ui.refresh()
		check(not game.ui.hub_action.visible, "shop prompt ends outside counter and shelves "+str(point))

func check_first_jar() -> void:
	var model = game.new_model()
	model.coins = 200
	model.materials = {"fiber":20,"resin":20}
	for id in ["gather1","bag1","wings1","meadow","gather2","reach","twin"]:
		check(model.buy(id), "prepare jar fixture: "+id)
	model.visited_meadow = true
	model.rose_sold = 6
	model.sold_total = 6
	model.p = model.HUB_TREE
	model.events.clear()
	game.model = model
	game._load_world()
	game.start_game()
	game.open_tree()
	game.ui.board.select_rank("reserve")
	game.ui._set_note(true)
	game.ui._detail()
	var coins: int = model.coins
	await tap(KEY_ENTER)
	check(game.mode=="play" and not model.completed and model.coins==coins-60 and "reserve" in model.owned,"confirm payment returns player to courtyard with a prepared jar")
	game.open_tree()
	game.ui.board.select_rank("reserve")
	game.ui._detail()
	check(game.ui.detail_level.text=="待封罐" and "蜜铺右边" in game.ui.detail_effect.text,"paid book points to the real jar")
	game.close_tree()
	var paid: Dictionary = game.read_progress(game.saved_path).payload
	var resumed = game.new_model()
	check(resumed.restore_payload(paid) and not resumed.completed and resumed.coins==coins-60,"resume between payment and pressing wax")
	game.model = resumed
	game._load_world()
	resumed.p = resumed.HUB_RESERVE
	game.ui.refresh()
	check(game.ui.hub_action.is_visible_in_tree() and game.ui.hub_action.text=="按上蜡封","the jar itself offers the bound action")
	var path: String = game.saved_path
	game.saved_path = path.path_join("unwritable")
	await tap(KEY_E)
	check(game.mode=="play" and not resumed.completed and resumed.coins==coins-60,"failed seal save retains the paid jar for a retry")
	game.saved_path = path
	game.reduced_motion = false
	press_key(KEY_E,true)
	press_key(KEY_E,false)
	check(game.mode=="station_entry" and resumed.completed,"seal commits before the pressing animation")
	game.test_mode = false
	game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	game.test_mode = true
	check(game.mode=="complete" and resumed.completed and resumed.coins==coins-60 and game.ui.complete.is_visible_in_tree(),"interacting at the jar shows the ending exactly after sealing")
	var cold = game.new_model()
	check(cold.restore_payload(game.read_progress(path).payload) and cold.completed and not cold.seal_jar(),"cold save keeps the seal and cannot pay twice")
	await tap(KEY_ENTER)
	check(game.mode=="play" and game.model.completed,"completion returns to free flight")

func check_pond_backup() -> void:
	var previous = game.new_model()
	previous.trip_index = 13
	previous.transition_to("pond")
	var data: Dictionary = previous.to_payload()
	var state: Dictionary = bytes_to_var(Marshalls.base64_to_raw(data.field))
	state.space_version = 3
	state.erase("landmark_sites")
	var coast = previous.MeadowLayout.build("pond",false)
	var sites = previous.Field._seeded_flower_sites(coast,14)
	for i in sites.size(): state.flowers[i].p = sites[i]*previous.MeadowLayout.GROUND_SCALE
	data.field = Marshalls.raw_to_base64(var_to_bytes(state))
	var original := JSON.stringify(data,"  ",true,true)
	var path := OS.get_temp_dir().path_join("regional-old-pond-%d.json" % OS.get_process_id())
	var backup := path+".pond-"+original.sha256_text()+".bak"
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(original)
	file.close()
	check(game.read_progress(path).ok and FileAccess.get_file_as_bytes(backup)==original.to_utf8_buffer(),"opening an older pond trip keeps a byte-exact rollback copy")
	check(game.read_progress(path).ok and FileAccess.get_file_as_bytes(path)==original.to_utf8_buffer(),"reopening before the first save reuses the backup and retains the original")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(backup)

func check_restart_confirmation() -> void:
	# This unreadable fixture reaches the same confirmation from the title's primary action.
	var original := "old honey progress"
	var file := FileAccess.open(game.saved_path,FileAccess.WRITE)
	file.store_string(original)
	file.close()
	game.save_blocked = true
	game.ui.show_mode("title")
	await tap(KEY_ENTER)
	check(game.ui.restart_dialog.visible and root.gui_get_focus_owner() == game.ui.restart_cancel,"restart opens with cancel focused")
	await tap(KEY_TAB)
	var confirm := root.gui_get_focus_owner() as Button
	check(confirm != null and confirm.text == "备份并重新开始","Tab reaches the explicit restart action")
	await tap(KEY_TAB)
	check(root.gui_get_focus_owner() == game.ui.restart_cancel,"Tab stays inside the paper dialog")
	var was_muted: bool = game.ui.muted
	await tap(KEY_M)
	var settings: Button = game.ui.menu_settings
	await map_pointer(settings,settings.size*.5,MOUSE_BUTTON_LEFT,true)
	await map_pointer(settings,settings.size*.5,MOUSE_BUTTON_LEFT,false)
	check(game.ui.muted == was_muted and game.mode == "title" and game.ui.restart_dialog.visible,"modal blocks menu clicks and global shortcuts")
	await tap(KEY_ESCAPE)
	check(not game.ui.restart_dialog.visible and root.gui_get_focus_owner() == game.ui.menu_primary,"Escape returns focus to the blocked-save opener")
	game.ui.menu_restart.grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check(not game.ui.restart_dialog.visible and root.gui_get_focus_owner() == game.ui.menu_restart and FileAccess.get_file_as_string(game.saved_path) == original,"default Enter cancels and retains progress")
	await tap(KEY_ENTER)
	await tap(KEY_TAB)
	await tap(KEY_ENTER)
	var base: String = game.saved_path.get_base_dir()
	var backups: Array[String] = []
	for name in DirAccess.get_files_at(base):
		if name.begins_with(game.saved_path.get_file()+".backup-"): backups.append(base.path_join(name))
	check(game.mode == "play" and not game.ui.restart_dialog.visible and backups.size() == 1 and FileAccess.get_file_as_string(backups[0]) == original,"explicit confirmation backs up the old file exactly once before restarting")
	for path in backups: DirAccess.remove_absolute(path)

func run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.sound.event_played.connect(func(cue: String): cues.append(cue))
	await frames(6)
	game.saved_path = OS.get_temp_dir().path_join("regional-ui-%d.json" % OS.get_process_id())
	game.save_blocked = false
	check_pond_backup()
	await check_restart_confirmation()
	check(game.mode == "play" and game.model.at_home(),"new playable courtyard")
	check(game.sound._music[0].stream == game.sound.SPRING and game.sound.SPRING.loop and game.sound._music[0].playing,"courtyard starts the looping spring recording")
	await tap(KEY_E)
	check(game.mode == "regions","entry opens destination")
	check(game.ui.meadow_button.disabled,"new profile cannot select purple")
	cues.clear()
	game.request_transition("pond")
	check(is_zero_approx(game.transition_elapsed),"courtyard departure keeps its dance")
	await tap(KEY_SPACE)
	await frames(4)
	check(game.model.area == "pond" and game.mode == "play","skip commits destination once")
	check(game.sound._area == "pond" and not game.sound._overlay, "pond music follows the committed area")
	check(game.sound._music[1].stream == game.sound.AUTUMN and game.sound.AUTUMN.loop and game.sound._music[1].playing and not game.sound._flute.playing,"pond starts the looping autumn recording without a flute cue")
	check(cues.count("depart_wind") == 1 and game.model.trip_index == 1,"one committed departure gives one rush of air")
	check(game.world.area_key == "pond","world follows region")
	await check_guard_reward("fiber")
	check(game.persist(),"active field persisted")
	var before: Dictionary = game.model.to_payload()
	game.pause_game()
	await frames(30)
	check(game.sound._area == "pond" and game.sound._overlay, "pause softens the score in place")
	check(game.model.to_payload() == before,"pause freezes phases and input")
	game.ui.menu_restart.grab_focus()
	await tap(KEY_ENTER)
	await tap(KEY_ESCAPE)
	check(game.mode == "pause" and root.gui_get_focus_owner() == game.ui.menu_restart and game.model.to_payload() == before,"Escape dismisses restart without resuming the outing")
	game.start_game()
	game.saved_path = OS.get_temp_dir() # Explicit failed-write fixture.
	game.model.field.departed = true
	game.reduced_motion = true
	game.model.return_requested = true
	await frames(2)
	check(game.transition_short,"reduced-motion return uses the short fade")
	await tap(KEY_SPACE)
	await frames(4)
	check(game.model.area == "pond" and game.mode == "play","failed save cannot leave field")
	game.saved_path = OS.get_temp_dir().path_join("regional-ui-%d.json" % OS.get_process_id())
	game.reduced_motion = false
	var gate_key := InputEventKey.new()
	gate_key.physical_keycode = KEY_E
	gate_key.pressed = true
	root.push_input(gate_key,true)
	check(game.mode == "transition" and not game.transition_short,"gate input starts the normal iris")
	var iris: ShaderMaterial = game.ui.transition_layer.shade_material
	var starting_radius: float = iris.get_shader_parameter("radius")
	game._advance_transition(1.0/60.0)
	var moving_radius: float = iris.get_shader_parameter("radius")
	check(moving_radius < starting_radius - 1.0,"return iris visibly closes on the first frame")
	check(game.model.area == "pond" and not game.transition_committed,"first response precedes save and scene change")
	gate_key.pressed = false
	root.push_input(gate_key,true)
	await tap(KEY_SPACE)
	await frames(4)
	check(game.model.at_home() and cues.count("arrival_bell") == 1,"one bell on the saved return")
	await check_station_entrances()
	await check_shop_shelves()
	game.model.p = game.model.HUB_TREE
	cues.clear()
	await tap(KEY_E)
	check(game.ui.growth_map.magnification>=2.75 and game.ui.board.selected=="gather","first book opens on a readable introductory skill")
	check(not game.ui.buy_button.visible and game.ui.conditions.shown_rows.any(func(r): return r.kind=="cost"),"unaffordable rank shows how to earn the missing resource")
	check(cues == ["book_open"], "opening an unaffordable page only sounds the book")
	game.ui.last_denied_msec = -1000
	cues.clear()
	await tap(KEY_ENTER)
	check(game.ui.skill_note.visible and cues.is_empty(),"first confirm opens the selected note safely")
	await tap(KEY_ENTER)
	check(game.ui.buy_button.disabled and cues == ["denied"], "confirming an inspected unaffordable rank gives a quiet refusal")
	await tap(KEY_ESCAPE)
	check(cues.back() == "book_close", "closing the book turns the page once")
	game.model.coins = 1000
	game.model.materials = {"fiber":100,"resin":100}
	game.model.p = game.model.HUB_TREE
	await tap(KEY_E)
	await frames(48)
	var flute: AudioStreamOggVorbis = game.sound._flute.stream
	check(game.mode == "tree" and game.sound._flute.playing and flute.loop and flute.get_length() >= 90.0,"the book plays the full-length flute score on loop")
	check(is_zero_approx(game.sound._music[0].volume_linear),"the courtyard stays silent while reading")
	var phrase = game.sound._flute.get_stream_playback()
	game.ui.board.select_node("gather")
	await frames(5)
	check(game.sound._flute.get_stream_playback() == phrase,"browsing the growth map keeps the same solo")
	phrase = null
	game.sound._flute.seek(22.0)
	await frames(3)
	await tap(KEY_ESCAPE)
	await frames(16)
	await tap(KEY_E)
	await frames(48)
	check(game.sound._flute.playing and game.sound._flute.get_playback_position() >= 21.0,"reopening after a full fade returns to the current passage")
	await check_map_camera()
	await check_bookmark_rules()
	await check_catalog_preview()
	var paid: int = game.model.coins
	var board = game.ui.board
	check(board.visible_ids().size() == 241 and not board.buttons.shortcut.visible,"all 241 regional cells can be inspected from a fresh profile")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	check(board.selected != "gather" and game.model.coins == paid,"direction selects a different cell without buying")
	var visited := {}
	for i in board.visible_ids().size():
		visited[board.selected] = true
		await tap(KEY_TAB)
	check(visited.size() == 241,"Tab visits every cell, including distant locked goals")
	board.select_node("twin")
	check(game.ui.buy_button.disabled and game.ui.detail_costs.coin.text == "29","locked double harvest shows its current regional price")
	await pad(JOY_BUTTON_A)
	check(game.model.coins == paid and not "twin" in game.model.owned,"confirming a locked cell cannot charge")
	await pad(JOY_BUTTON_B)
	check(game.mode == "play","controller back returns from journal to garden")
	await tap(KEY_E)
	board.select_node("gather")
	cues.clear()
	await pad(JOY_BUTTON_A)
	check(cues == ["buy"], "paid upgrade has its own confirmation")
	check("gather1" in game.model.owned and game.model.coins == paid-4,"real purchase commits")
	game.buy_upgrade("gather1")
	check(game.model.coins == paid-4,"duplicate cannot spend")
	for id in ["bag1","wings1","meadow","supply1"]: game.buy_upgrade(id)
	check(cues.count("buy") == 5 and not cues.has("unlock"), "area unlock never doubles a purchase jingle")
	game.ui.refresh()
	check(game.ui.board.buttons.supply.visible and "supply1" in game.model.owned,"resource growth appears and purchases")
	check(not game.ui.board.buttons.shortcut.visible,"obsolete shortcut never exposed")
	check(not game.ui.meadow_button.disabled,"purchase enables destination")
	check(not "细雨" in all_text(game.ui) and not "F 使用近道" in all_text(game.ui),"help follows current rules")
	game.close_tree()
	game.model.p = game.model.HUB_DEPART
	game.open_regions()
	var working_save: String = game.saved_path
	cues.clear()
	game.saved_path = OS.get_temp_dir()
	game.request_transition("meadow")
	await tap(KEY_SPACE)
	check(game.model.area == "hub" and not cues.has("depart_wind"),"failed meadow travel leaves the courtyard score alone")
	game.saved_path = working_save
	game.open_regions()
	game.request_transition("meadow")
	await tap(KEY_SPACE)
	await frames(4)
	check(game.model.area == "meadow" and game.model.field.max_energy() == 50 and game.model.field.capacity() == 10,"incremental growth reaches actual field")
	await frames(12) # Let a rapid book-to-map transition finish its closing fade.
	check(game.sound._area == "meadow" and not game.sound._flute.playing and game.sound._music[1].playing, "meadow plays the autumn score with its leaf bed")
	cues.clear()
	await check_guard_reward("resin")
	check(game.model.field.supply_rank == 1,"purchased abundance reaches the field")
	game.pause_game()
	check(game.persist(),"purple midtrip save")
	var clone = game.new_model()
	check(clone.restore_payload(game.model.to_payload()),"same validator accepts committed save")
	check(clone.field.flowers == game.model.field.flowers,"purple exact phases retained")
	for size in [Vector2i(960,600),Vector2i(1280,800)]:
		root.size = size
		await frames(4)
		check(game.ui.menu.is_visible_in_tree() and game.ui.menu_guide.is_visible_in_tree(),"pause available at "+str(size))
	game.start_game()
	game.model.field.p = game.model.field.layout.nodes[0].p
	game.model._sync_field()
	game.request_transition("hub")
	game._advance_transition(10.0)
	check(game.model.at_home() and game.model.last_region == "meadow","return from violet changes courtyard ink")
	var reload = game.new_model()
	check(reload.restore_payload(game.read_progress(game.saved_path).payload),"existing v2 economy file loads after a colour change")
	game.model = reload
	game._load_world()
	check(game.model.last_region == "meadow","cold load restores this slot's violet ink")
	await check_station_entrances()
	check(game.model.last_region == "meadow","browsing stations keeps the same ink")
	game.model.p = game.model.HUB_DEPART
	game.request_transition("pond")
	game._advance_transition(10.0)
	game.request_transition("hub")
	game._advance_transition(10.0)
	check(game.model.at_home() and game.model.last_region == "pond","next pond return restores teal ink")
	await check_first_jar()
	gate_inputs()
	check_twin_pickup()
	game.queue_free()
	await frames(3)
	# The audio driver drains on wall time even with --fixed-fps.
	var drain_until := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < drain_until:
		OS.delay_msec(10)
		await process_frame
	print("Regional UI: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func press_key(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = pressed
	root.push_input(key,true)

func gate_input(mouse: bool, pressed: bool) -> void:
	if not mouse:
		press_key(KEY_E,pressed)
		return
	var click := InputEventMouseButton.new()
	click.position = Vector2(480,340)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	root.push_input(click,true)

func commit_gate() -> void:
	press_key(KEY_SPACE,true)
	press_key(KEY_SPACE,false)
	game._process(.001)

func gate_inputs() -> void:
	# Advance the ordinary scene deterministically around input edges.
	game.set_process(false)
	game.restart_game()
	var writable: String = game.saved_path
	for mouse in [false,true]:
		for route in ["at gate","tap across","hold across"]:
			check(game.model.transition_to("pond"),"set up native gate input")
			game._load_world()
			var field = game.model.field
			field.departed = route != "at gate"
			# A full bag isolates flight cost if the route seed puts a flower beside the gate.
			var carried: int = game.model.capacity()
			game.model.cargo.blue = carried
			game.model.campaign_economy.goods.adopt_legacy(game.model)
			field.cargo = carried
			if field.departed:
				field.p = field.layout.nodes[0].p + Vector2.RIGHT * (149 if route == "hold across" else 130)
				field.v = Vector2.LEFT * field.SPEED
				field.energy = .11 if route == "hold across" else .01
			game.model._sync_field()
			game.model.update_camera()
			var previous: int = game.event_log.filter(func(e):return e.kind=="return").size()
			gate_input(mouse,true)
			if route == "hold across":
				press_key(KEY_A,true)
				game._process(.1)
				check(game.mode=="play" and not field.at_entry(),"holding outside gate cannot start return")
				game._process(.05)
				press_key(KEY_A,false)
			gate_input(mouse,false)
			game._process(.1)
			check(game.mode=="transition" and game.transition_target=="hub","native keyboard/mouse return: "+route)
			if mouse and route == "tap across":
				game.saved_path = OS.get_temp_dir()
				commit_gate()
				game._process(.1)
				check(game.mode=="play" and game.model.interaction()=="home" and game.model.energy==0 and game.model.cargo.blue==carried,"zero-energy arrival can retry a failed write")
				game.saved_path = writable
				gate_input(mouse,true)
				gate_input(mouse,false)
			gate_input(mouse,true)
			gate_input(mouse,false)
			commit_gate()
			check(game.mode=="play" and game.model.at_home() and game.model.cargo.blue==carried and game.model.energy==game.model.max_energy(),"saved and restored full arrival by ordinary input")
			check(game.event_log.filter(func(e):return e.kind=="return").size()==previous+1,"repeated native presses pay out once")
			var restored = game.new_model()
			check(restored.restore_payload(game.read_progress(writable).payload) and restored.at_home() and restored.cargo.blue==carried,"ordinary return persisted with cargo")
	# A live bee can still fly after a failed return transaction.
	game.model.transition_to("pond")
	game._load_world()
	var field = game.model.field
	field.departed = true
	field.p = field.layout.nodes[0].p + Vector2.RIGHT * 130
	field.v = Vector2.LEFT * field.SPEED
	game.model._sync_field()
	gate_input(true,true)
	game._process(.1)
	gate_input(true,false)
	game.saved_path = OS.get_temp_dir()
	commit_gate()
	var before: Vector2 = game.model.p
	press_key(KEY_D,true)
	game._process(.1)
	press_key(KEY_D,false)
	check(game.mode=="play" and game.model.field.phase=="active" and game.model.p.x>before.x,"failed return with stamina preserves flight controls")
	game.saved_path = writable
