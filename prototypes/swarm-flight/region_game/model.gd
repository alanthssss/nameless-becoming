extends "res://region_game/garden_growth_profile.gd"
## The approved resource world with the existing courtyard economy.
## A canonical v5 home profile preserves its transaction validation; the field
## has a separate, bounded binary snapshot inside this versioned JSON envelope.
const Profile = preload("res://nectar_harvest_model.gd")
const Field = preload("res://region_game/field.gd")
const MeadowLayout = preload("res://region_game/layout.gd")
const HUB_RESERVE := Vector2(520,539)
const PROFILE_KEYS := ["coins","cargo","materials","owned","completed","trip_index","sold_total","rose_sold","visited_meadow"]
var _courtyard_paper := PackedVector2Array([Vector2(694,350),Vector2(925,350),Vector2(892,479),Vector2(632,469)])
var field
var camera_offset := Vector2.ZERO
var last_trip := {}
# Decorative ink for this courtyard visit, restored independently of the v2 economy save.
var last_region := "pond"
var return_requested := false
var field_history := {}
var garden_practice := preload("res://region_game/garden_fieldcraft.gd").new()
var entry_pressed := false
var harvest_needs_release: bool:
	get: return field != null and field.harvest_needs_release

func _init() -> void:
	super(true)

func resource_rank() -> int: return skill_level("supply")

func seal_jar() -> bool:
	if interaction() != "seal": return false
	completed = true
	emit("complete",HUB_RESERVE)
	return true

func rain_exposed() -> bool: return false

func interaction() -> String:
	if at_home():
		if not feast_rung and "feast" in owned and p.distance_to(HUB_BELL) <= 55: return "banquet_bell"
		if completed and not garden_lit and signatures_learned() >= 2 and p.distance_to(HUB_LAMP) <= 53: return "path_lamp"
		if "reserve" in owned and not completed and p.distance_to(HUB_RESERVE) <= 64.0: return "seal"
		# Counter, sloped paper, and suspended lamp in the 1280 × 800 courtyard.
		if Rect2(150,315,297,188).has_point(p) or p.distance_to(Vector2(300,505)) <= 88.0: return "shop"
		if Geometry2D.is_point_in_polygon(p,_courtyard_paper) or p.distance_to(Vector2(775,480)) <= 92.0: return "tree"
		var lamp := Geometry2D.get_closest_point_to_segment(p,Vector2(1011,352),HUB_DEPART)
		if p.distance_to(lamp) <= 83.0: return "depart"
		return ""
	return "home" if field != null and field.at_entry() else ""

func update_camera() -> void:
	var visible_size := MeadowLayout.VIEWPORT / MeadowLayout.FIELD_ZOOM
	camera_offset = Vector2.ZERO if at_home() else (p-visible_size*.5).clamp(MeadowLayout.PLATE.position,MeadowLayout.PLATE.end-visible_size)
	camera_x = camera_offset.x
	chapter.region = 1 if area == "meadow" else 0

func screen_to_field(point: Vector2) -> Vector2:
	return point if at_home() else camera_offset+point/MeadowLayout.FIELD_ZOOM

func clear_controls() -> void:
	super.clear_controls()
	entry_pressed = false
	if field != null:
		field.harvest_needs_release = false
		field.charge = 0.0
		field.fork_charge = 0.0
		field.charging = false
		field._locked.clear()

func flower_point(flower: Dictionary) -> Vector2:
	return flower.p if flower.has("p") else super.flower_point(flower)

func transition_to(destination: String,via: String = "gate") -> bool:
	if via != "gate" or (destination != "hub" and destination not in AREAS) or destination == area: return false
	if GATES.has(destination) and GATES[destination] not in owned: return false
	var previous := area
	if at_home():
		if interaction() != "depart" or destination == "hub": return false
		trip_index += 1
		field = Field.new()
		field.configure("violet" if destination == "meadow" else destination,1,trip_index)
		field.stats.owned.assign(owned)
		field.set_supply_rank(resource_rank())
		field.energy = max_energy()
		field.cargo = cargo_total()
		area = destination
		if area not in garden_visited: garden_visited.append(area)
		departure_stock = local_nectar()
		campaign_economy.on_depart(self,area)
		field.skills.context = field_history.duplicate(true)
		field.skills.context.marked_pairs = field_history.get("map_pairs",{}).get(area,[])
		_bind_capacity()
		garden_practice.depart(self)
		phase = "field"
		if destination == "meadow": visited_meadow = true
		_sync_field()
		emit("depart",p,trip_index)
	else:
		if destination != "hub" or not field.at_entry(): return false
		last_trip = field.summary()
		last_trip.result = "returned"
		returned_nectar[area] += maxi(campaign_economy.current_trip_return(self,area),local_nectar()-departure_stock)
		if area == "forest": returned_acorns += field.material_count
		finish_garden_trip(false)
		_return_home()
		emit("return",p,cargo_total())
		events[-1]["cargo"] = cargo.merged(garden_stock)
		events[-1]["materials"] = materials.merged(garden_materials)
		events[-1]["from_region"] = previous
	update_camera()
	emit("area_change",p)
	events[-1]["from"] = previous
	events[-1]["to"] = area
	return true

func local_nectar() -> int:
	return int(cargo.get(NECTAR[area],garden_stock.get(area,0)))

func _bind_capacity() -> void:
	field.capacity_bonus = capacity() - field.stats.capacity()
	if skill_level("carry_flower_sleeve") or skill_level("carry_lining"):
		field.special_allowance = _flower_allowance
	else: field.special_allowance = Callable()

func _flower_allowance(twin: bool,flower_id: int) -> int:
	return campaign_economy.harvest_allowance(self,campaign_economy.color_for(area,flower_id),twin)

func finish_garden_trip(rescued: bool) -> void:
	if not rescued and field.skills.results.get("pairhunt",false) and field.material_count>0: earn_garden_proof("forage_pairhunt")
	if not rescued and not field.skills.results.get("pairs",[]).is_empty():
		var samples: Dictionary = field_history.get("samples",{})
		samples[area] = field.skills.results.pairs.duplicate(true)
		field_history.samples = samples
	_remember_field_trip(area)
	garden_practice.finish_trip(self,rescued)
	campaign_economy.on_return(self,area,rescued)

func _remember_field_trip(origin: String) -> void:
	field_history["last_region"] = origin
	for key in ["manual","defeated","counter"]:
		field_history["last_"+key] = field.skills.results.get(key,false if key == "counter" else 0)

func _return_home() -> void:
	return_requested = false
	field = null
	area = "hub"
	phase = "home"
	p = HOME
	v = Vector2.ZERO
	energy = max_energy()
	burst_left = 0.0
	clear_controls()
	flowers = flower_layout(trip_index)
	creatures = Encounters.layout(trip_index)
	drops.clear()

func _sync_field() -> void:
	p = field.p
	v = field.v
	face = field.face
	energy = maxf(0,field.energy)
	charge = field.charge
	charging = field.charging
	burst_left = field.burst_left
	pulse_left = field.pulse_left
	pulse_action_left = field.pulse_flash
	field_time = field.elapsed
	flowers.clear()
	for f in field.flowers:
		var item: Dictionary = f.duplicate()
		item.id = str(f.id)
		item.region = 1 if area == "meadow" else 0
		item.type = campaign_economy.color_for(area,f.id)
		flowers.append(item)
	creatures.clear()
	for guard in field.guards:
		if field.materials[guard.slot].enabled:
			creatures.append({"id":str(guard.slot),"pos":guard.position(),"region":1 if area=="meadow" else 0,"state":guard.state})
	harvesting_ids.clear()
	if field.last_action == "采蜜中":
		for id in field._locked:
			if not field.guard_blocks(id): harvesting_ids.append(str(id))

func step(delta: float,move: Vector2,collect: bool,space_held: bool,pulse_held: bool = false,aim: Vector2 = Vector2.ZERO) -> void:
	if at_home():
		super.step(delta,move,collect,space_held,pulse_held,aim)
		update_camera()
		return
	if field.phase != "active" or not is_finite(delta) or delta <= 0: return
	var pressed_this_frame := entry_pressed
	entry_pressed = false
	var remaining := minf(delta,0.1)
	while remaining > 0.00001 and field != null:
		var dt := minf(remaining,0.05)
		remaining -= dt
		var before_cargo: int = field.cargo
		var before_material: int = field.material_count
		var before_event: int = field.events.size()
		var before_burst: float = field.burst_left
		garden_practice.before_step(self,dt,move,collect and not pulse_held and not field.harvest_needs_release)
		field.step(dt,move,collect,space_held,pulse_held,aim,pressed_this_frame)
		garden_practice.after_step(self,dt,move)
		campaign_economy.tick(self,dt)
		var basket := cargo if area in ["pond","meadow"] else garden_stock
		basket[NECTAR[area]] += field.cargo-before_cargo
		# Each defeated guard supplies its own species' material.
		if before_material != field.material_count:
			for i in range(before_event,field.events.size()):
				var pickup: Dictionary = field.events[i]
				if pickup.kind != "material_picked": continue
				var kind: String = pickup.get("material_kind",MATERIAL[area])
				var satchel := materials if kind in materials else garden_materials
				satchel[kind] += 1
		_sync_field()
		if field.burst_left > before_burst: emit("dash",p)
		for i in range(before_event,field.events.size()):
			_translate_event(field.events[i])
		if cargo_total() >= capacity() and not _full_announced:
			emit("full",p,capacity())
			_full_announced = true
		if field.phase == "exhausted":
			last_trip = field.summary()
			var old_area := area
			_remember_field_trip(old_area)
			var lost_from := cargo_total()
			var before_rescue := cargo.merged(garden_stock)
			campaign_economy.before_rescue(self)
			for key in garden_stock: garden_stock[key] = floori(garden_stock[key]*.5)
			# Keep the field until protected cargo and its original lots are reconciled.
			super._rescue()
			campaign_economy.on_return(self,old_area,true)
			garden_practice.finish_trip(self,true)
			field = null
			events[-1].amount = maxi(0,lost_from-cargo_total())
			events[-1].cargo = cargo.merged(garden_stock)
			events[-1].materials = materials.merged(garden_materials)
			events[-1].from_region = old_area
			for kind in before_rescue: events[-1].lost[kind] = maxi(0,int(before_rescue[kind])-int(events[-1].cargo[kind]))
			flowers = flower_layout(trip_index)
			creatures = Encounters.layout(trip_index)
		elif field.phase == "returned":
			return_requested = true
			break
	update_camera()

func _translate_event(e: Dictionary) -> void:
	var kind: String = e.kind
	var at := p
	if e.has("world_target"):
		at = e.world_target
	elif int(e.id) >= 0 and (kind.begins_with("flower_") or kind == "nectar_picked" or kind.begins_with("material_")):
		at = field.flowers[e.id].p if kind.begins_with("flower_") or kind == "nectar_picked" else field.materials[e.id].p
	if kind == "nectar_picked":
		emit("harvest",at,1)
		var color: String = campaign_economy.color_for(area,e.id)
		events[-1].type = color
		events[-1].origin = area
		campaign_economy.on_harvest(self,area,color,e.id,e.get("twin",false))
		if not field.special_allowance.is_null(): _bind_capacity()
		if not e.get("planted",false): garden_practice.harvest(self,int(e.id),e.get("assisted",false))
	elif kind == "material_picked":
		emit("material",at,1)
		events[-1].type = e.get("material_kind",MATERIAL[area])
		events[-1].guard_slot = e.id
	elif kind == "pulse_empty":
		emit("pulse_empty",p)
		events[-1].direction = e.direction
		events[-1].to = at
		events[-1].power = e.power
	elif kind in ["material_hit","guard_hit"]:
		emit("pulse",p,1)
		events[-1].direction = face
		events[-1].to = at
		if kind == "material_hit": events[-1].source_id = e.id
		else:
			events[-1].guard_hit = true
			for key in ["power","damage","counter","guard_slot"]:
				events[-1][key] = e[key]
	elif kind == "garden_proof": earn_garden_proof(e.proof)
	elif kind not in ["returned","exhausted"]:
		emit(kind,at,int(e.id))

func _profile() -> RefCounted:
	var result = Profile.new(true)
	for key in PROFILE_KEYS:
		if get(key) is Array or get(key) is Dictionary: result.set(key,get(key).duplicate(true))
		else: result.set(key,get(key))
	result.owned.assign(owned.filter(func(id): return id in UPGRADE_IDS))
	# v4 stores the full, origin-aware basket in the campaign section.
	result.cargo = {"blue":0,"rose":0}
	result.flowers = flower_layout(trip_index)
	result.creatures = Encounters.layout(trip_index)
	result.energy = result.max_energy()
	if at_home():
		result.p = p
		result.v = v
		result.face = face
	return result

func to_payload() -> Dictionary:
	var snapshot := ""
	if field != null:
		var state: Dictionary = field.snapshot()
		# Metrics are recorded separately; keep saves bounded during long visits.
		state.trace = []
		state.events = []
		snapshot = Marshalls.raw_to_base64(var_to_bytes(state))
	var campaign := {"stock":garden_stock,"materials":garden_materials,"basket":cargo,"brought":returned_nectar,
		"acorns":returned_acorns,"visited":garden_visited,"proofs":garden_proofs,"lit":garden_lit,"rung":feast_rung,
		"start_stock":departure_stock,"economy":campaign_economy.snapshot(),"practice":garden_practice.snapshot(),
		"history":field_history}
	return {"id":"nectar-regions","version":4,"profile":_profile().to_payload(),"field":snapshot,
		"resource_growth":owned.filter(func(id): return id not in UPGRADE_IDS),"campaign":campaign.duplicate(true)}

func _counts(data: Variant, keys: Array) -> bool:
	if not data is Dictionary or not keys_match(data,keys): return false
	for key in keys:
		if not whole(data[key],0,1000000000): return false
	return true

func restore_payload(data) -> bool:
	if not data is Dictionary or not whole(data.get("version"),2,4): return false
	var expected := ["id","version","profile","field","resource_growth"]
	if data.version == 4: expected.append("campaign")
	if not keys_match(data,expected) or data.id != "nectar-regions" or not data.field is String or data.field.length() > 220000: return false
	var next_profile = Profile.new(data.version >= 3)
	if not next_profile.restore_payload(data.profile) or not next_profile.at_home() or "shortcut" in next_profile.owned: return false
	var candidate = get_script().new()
	for key in PROFILE_KEYS:
		if candidate.get(key) is Array: candidate.get(key).assign(next_profile.get(key))
		else: candidate.set(key,next_profile.get(key))
	var extra: Array[String] = []
	if not data.resource_growth is Array or data.resource_growth.size() > 776: return false
	for id in data.resource_growth:
		if not id is String or id == "start" or candidate.upgrade(id).is_empty() or id in candidate.owned: return false
		if data.version < 4 and id not in ["supply1","supply2"]: return false
		candidate.owned.append(id)
		extra.append(id)
	if data.version == 4:
		if next_profile.cargo_total() != 0 or not candidate._load_campaign(data.campaign): return false
	else:
		if next_profile.visited_meadow: candidate.garden_visited.append("meadow")
		if next_profile.trip_index>0: candidate.garden_visited.append("pond")
		# Only previously sold purple honey proves its origin; old blue totals could include rescued loads.
	for id in extra:
		if not candidate._missing_prerequisite(Catalog.rank(id)).is_empty(): return false
		for requirement in candidate.rank_world_conditions(id):
			if not requirement.met: return false
	if candidate.cargo_total() > candidate.capacity(): return false
	var expected_rank: int = candidate.resource_rank()
	var next_field
	if not data.field.is_empty():
		var decoded = bytes_to_var(Marshalls.base64_to_raw(data.field))
		next_field = Field.new()
		if not decoded is Dictionary: return false
		next_field.save_capacity = candidate.cargo_total() if candidate.cargo_total() > candidate.capacity() else candidate.capacity()
		if not next_field.restore(decoded,true) or next_field.supply_rank != expected_rank: return false
		if next_field.flower_bay and not ("petal_trace1" in candidate.owned or "reed_flick1" in candidate.owned): return false
		if next_field.region == "violet" and ("meadow" not in next_profile.owned or not next_profile.visited_meadow): return false
		var destination := "meadow" if next_field.region == "violet" else str(next_field.region)
		if GATES.has(destination) and GATES[destination] not in candidate.owned: return false
		if next_profile.trip_index < 1 or next_field.trip_seed != next_profile.trip_index: return false
		if next_field.cargo != candidate.cargo_total() or next_field.energy > next_profile.max_energy(): return false
		if next_field.v.length() > 700.01 or absf(next_field.face.length()-1.0) > 0.001: return false
		if next_field.charge > 0.32 or next_field.burst_left > 0.32 or (not next_field.charging and next_field.charge != 0): return false
		# Field.restore settles still-detached old rewards. Reconcile only that
		# delta with the profile, which already includes all earlier pickups.
		var vault: Dictionary = candidate.materials if destination in ["pond","meadow"] else candidate.garden_materials
		vault[MATERIAL[destination]] += next_field.material_count-decoded.material_count
		next_field.stats.owned.assign(next_profile.owned+extra)
	for key in PROFILE_KEYS:
		if get(key) is Array: get(key).assign(candidate.get(key))
		else: set(key,candidate.get(key))
	for key in ["garden_stock","garden_materials","returned_nectar","returned_acorns","garden_visited","garden_proofs","garden_lit","feast_rung","departure_stock","campaign_economy","garden_practice","field_history"]:
		set(key,candidate.get(key))
	field = next_field
	if field == null:
		area = "hub"
		phase = "home"
		p = next_profile.p
		v = next_profile.v
		face = next_profile.face
		energy = max_energy()
		flowers = flower_layout(trip_index)
		creatures = Encounters.layout(trip_index)
		burst_left = 0.0
		clear_controls()
	else:
		area = "meadow" if field.region == "violet" else field.region
		_bind_capacity()
		garden_practice._rebuild(self)
		phase = "field"
		_sync_field()
	return_requested = field != null and field.phase == "returned"
	entry_pressed = false
	events.clear()
	_full_announced = cargo_total() >= capacity()
	update_camera()
	return true


func _load_campaign(c: Variant) -> bool:
	if not c is Dictionary or not keys_match(c,["stock","materials","basket","brought","acorns","visited","proofs","lit","rung","start_stock","economy","practice","history"]): return false
	if not _counts(c.basket,["blue","rose"]) or not _counts(c.stock,["forest","hedge"]) or not _counts(c.materials,["acorn","silk"]) or not _counts(c.brought,AREAS): return false
	if not c.visited is Array or not c.proofs is Array or not c.lit is bool or not c.rung is bool: return false
	if not whole(c.acorns,0,1000000000) or not whole(c.start_stock,0,1000000000): return false
	for a in c.visited:
		if a not in AREAS or a in garden_visited or (a in GATES and GATES[a] not in owned): return false
		garden_visited.append(a)
	for a in AREAS:
		if c.brought[a] > 0 and a not in garden_visited: return false
	if c.acorns > 0 and "forest" not in garden_visited: return false
	if c.lit and (not completed or signatures_learned() < 2): return false
	if c.rung and "feast" not in owned: return false
	for id in c.proofs:
		if id not in Catalog.data().caps or id in garden_proofs or skill_level(id) == 0 or "banquet_board" not in owned: return false
		garden_proofs.append(id)
	if not _valid_field_history(c.history) or not campaign_economy.restore(c.economy) or not garden_practice.restore(c.practice): return false
	for name in AREAS:
		var inventory: int = c.basket[NECTAR[name]] if name in ["pond","meadow"] else c.stock[name]
		if campaign_economy.goods.quantity(campaign_economy.G.HAND,{"area":name}) > inventory: return false
	field_history = c.history.duplicate(true)
	cargo = c.basket.duplicate()
	garden_stock = c.stock.duplicate()
	garden_materials = c.materials.duplicate()
	returned_nectar = c.brought.duplicate()
	returned_acorns = int(c.acorns)
	departure_stock = int(c.start_stock)
	garden_lit = c.lit
	feast_rung = c.rung
	return true


func _valid_field_history(history: Variant) -> bool:
	if not history is Dictionary: return false
	for key in history:
		var item = history[key]
		match key:
			"last_region":
				if item not in AREAS: return false
			"last_manual","last_defeated":
				if not whole(item,0,1000000000): return false
			"last_counter":
				if not item is bool: return false
			"honey_color":
				if item not in ["blue","rose"]: return false
			"guard_kind":
				if item not in ["butterfly","bird","squirrel","spider"]: return false
			"samples","map_pairs":
				if not item is Dictionary: return false
				for origin in item:
					if origin not in AREAS or not item[origin] is Array or item[origin].size()>1260: return false
					for pair in item[origin]:
						if not pair is Array or pair.size()!=2: return false
						if not whole(pair[0],0,35) or not whole(pair[1],0,35) or pair[0]==pair[1]: return false
			_: return false
	return true
