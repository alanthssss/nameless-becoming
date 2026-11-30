extends SceneTree
const Field = preload("res://region_game/field.gd")
const Model = preload("res://region_game/model.gd")
const ID := Field.GUARD_FLOWER_ID
const DT := 0.05
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL " + label)

func at_guard(region := "pond"):
	var field = Field.new()
	field.configure(region,0,1)
	field.p = field.flowers[ID].p
	return field

func advance(field, ticks: int, collect := false) -> void:
	for i in ticks:
		field.step(DT,Vector2.ZERO,collect)

func wait_for(field, state: String, collect := false) -> void:
	for i in 200:
		if field.guard_state == state: return
		advance(field,1,collect)
	check(false,"did not reach " + state)

func _initialize() -> void:
	harvest_window()
	empty_flowers()
	single_target()
	regional_save()
	print("Pond guard: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func harvest_window() -> void:
	var field = at_guard()
	var flower: Dictionary = field.flowers[ID]
	advance(field,1,true)
	check(field.guard_state == "warn" and field.guard_facing() == 1.0,"approach gives a forward-facing warning")
	advance(field,14,true)
	var before := float(flower.progress)
	check(before > 0.0 and field.guard_state == "warn","warning permits normal flower contact")
	wait_for(field,"sweep",true)
	var paused := float(flower.progress)
	var harvested := float(field.harvest_seconds)
	var stamina := float(field.energy)
	advance(field,7,true)
	check(field.guard_blocks(ID) and not field.guard_blocks(0),"only the contested flower is occupied")
	check(is_equal_approx(flower.progress,paused) and ID in field._locked and paused >= before,"holding harvest preserves the same lock and progress")
	check(is_equal_approx(field.harvest_seconds,harvested) and is_equal_approx(field.energy,stamina-7*DT*.6),"blocked contact spends only idle stamina")
	wait_for(field,"recover",true)
	advance(field,36,true)
	check(field.cargo >= 1 and flower.stock == 0 and field.guard_state == "recover","basic bee can finish its flower during the open window")

	var twin = at_guard()
	twin.stats.owned.append("twin")
	# Place the existing safe flower within the same basic reach to isolate the two lock slots.
	twin.flowers[0].p = twin.p + Vector2(15,0)
	wait_for(twin,"sweep",true)
	var safe := float(twin.flowers[0].progress)
	paused = float(twin.flowers[ID].progress)
	advance(twin,5,true)
	check(twin.flowers[0].progress > safe and is_equal_approx(twin.flowers[ID].progress,paused),"twin harvest keeps working the unoccupied slot")
	twin.p = twin.flowers[0].p
	twin.step(DT,Vector2.ZERO,false)
	twin.step(DT,Vector2.ZERO,true)
	check(0 in twin._locked and twin.flowers[0].progress > safe,"moving to an ordinary flower remains available")

func empty_flowers() -> void:
	var field = at_guard()
	field._after_nectar_picked(field.flowers[ID])
	advance(field,44,true)
	check(field.guard_state == "perch" and not field.guard_blocks(ID),"empty and refilling flowers do not trigger a pass")
	field = at_guard()
	advance(field,5)
	field.flowers[ID].progress = .99
	advance(field,1,true)
	advance(field,24)
	check(field.cargo == 1 and field.guard_state == "perch","collecting before the pass cancels the warning")
	var violet = at_guard("violet")
	advance(violet,50,true)
	check(violet.guard_state == "none" and violet.cargo > 0 and not violet.snapshot().has("guard"),"violet stays clear and its snapshot has no guard")

func single_target() -> void:
	var field = at_guard()
	advance(field,1)
	var aim: Vector2 = field.p.direction_to(field.guard_position())
	var stamina := float(field.energy)
	field.step(DT,Vector2.ZERO,false,false,true,-aim)
	check(field.guard_state == "warn" and is_equal_approx(field.energy,stamina-DT*.6),"a backwards beat misses and costs no extra stamina")
	var start: Vector2 = field.guard_position()
	field.step(DT,Vector2.ZERO,false,false,true,aim)
	check(field.guard_state == "flee" and start.distance_to(field.guard_position()) < 3.0,"one aimed beat starts a continuous retreat")
	check(field.guard_facing() == -1.0 and is_equal_approx(field.energy,stamina-2.0-2*DT*.6),"successful repulsion uses the ordinary beat cost")
	advance(field,5)
	check(start.distance_to(field.guard_position()) > 20.0,"visible displacement precedes absence")
	wait_for(field,"away")
	var saved: Dictionary = field.snapshot()
	var clone = Field.new()
	check(clone.restore(saved),"repelled guard restores from field snapshot")
	advance(clone,40,true)
	advance(field,40,true)
	check(field.guard_state == "away" and field.cargo >= 1 and field.material_count == 0,"safe opening lasts a basic harvest and awards no enemy loot")
	check(clone.guard_position() == field.guard_position() and clone.snapshot().guard == field.snapshot().guard,"resume preserves the escape interval")
	wait_for(field,"return")
	var start_return: Vector2 = field.guard_position()
	advance(field,7)
	check(start_return.distance_to(field.guard_position()) > 12.0 and field.guard_facing() == 1.0,"return approaches the perch from the retreat side")
	wait_for(field,"perch")
	check(field.flowers[ID].stock == 0 and field.guard_state == "perch","recovery never regenerates flower stock")

	var overlap = at_guard()
	var material: Dictionary = overlap.materials[0]
	# Put an eligible ripe tuft between bee and guard; one pulse may affect only the nearer target.
	var direction: Vector2 = overlap.p.direction_to(overlap.guard_position())
	material.anchor = overlap.p + direction*10.0
	material.p = material.anchor
	overlap.step(DT,Vector2.ZERO,false,false,true,direction)
	check(overlap.material_count == 1 and material.taken and overlap.guard_state == "warn","nearer material retains its existing wingbeat and same-tick pickup")
	var charging = at_guard()
	charging.step(DT,Vector2.ZERO,false,true,true,charging.p.direction_to(charging.guard_position()))
	check(charging.charging and charging.guard_state == "warn","charging still excludes a simultaneous guard beat")

func regional_save() -> void:
	var model = Model.new()
	check(model.transition_to("pond"),"ordinary courtyard departure opens the pond")
	model.field.p = model.field.flowers[ID].p
	model.step(DT,Vector2.ZERO,true,false)
	var old_data: Dictionary = model.to_payload()
	var decoded: Dictionary = bytes_to_var(Marshalls.base64_to_raw(old_data.field))
	decoded.erase("guard")
	old_data.field = Marshalls.raw_to_base64(var_to_bytes(decoded))
	var clone = Model.new()
	check(clone.restore_payload(old_data) and clone.field.guard_state == "perch","old mid-pond save starts the guard at rest")
	check(clone.p == model.p and clone.field.flowers == model.field.flowers and clone.owned == model.owned,"legacy restore preserves location, flowers and purchases")
	var before: Dictionary = clone.to_payload()
	decoded.guard = {"state":"sweep","time":100.0,"flee_from":Vector2.ZERO,"flee_side":1}
	old_data.field = Marshalls.raw_to_base64(var_to_bytes(decoded))
	check(not clone.restore_payload(old_data) and clone.to_payload() == before,"invalid guard timer cannot partially replace a profile")
	model.step(DT,Vector2.ZERO,false,false,true,model.p.direction_to(model.field.guard_position()))
	var pulses: Array = model.events.filter(func(event): return event.kind == "pulse")
	check(pulses.size() == 1 and pulses[0].has("to") and not pulses[0].has("source_id"),"gameplay publishes an aimed pulse on the guard without a material hit")
	model.field.energy = .001
	model.step(DT,Vector2.ZERO,false,false,true)
	check(model.at_home() and model.field == null,"exhaustion during the encounter still returns home")
