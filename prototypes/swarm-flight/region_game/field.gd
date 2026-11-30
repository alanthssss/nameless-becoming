extends "res://region_greybox/model.gd"
## Potential sites are spread through the meadow; undiscovered fertility is
## absent from the scene, not represented by empty collectible markers.
const RegionalLayout = preload("res://region_game/layout.gd")
const INITIAL_SITES := [0,3,6,8,10,12,15,18,20,22,24,26,28,30,32,34]
const MIDDLE_EXTRA := [1,4,7,13,16,21,27,33]
const NECTAR_SECONDS := [20.0,14.0,10.0]
const OPEN_FLOWER_AGE_RATE := 0.45
const RESIN_REACH := 64.0
const RESIN_SECONDS := 0.8
const TUFT_DRIFT := 24.0
# Pixel registration in a 970×561 proof of the entire pond painting, including the handle.
const JAR_RECT := Rect2(RegionalLayout.PLATE.position + Vector2(93,161)/Vector2(970,561)*RegionalLayout.PLATE.size,
		Vector2(64,79)/Vector2(970,561)*RegionalLayout.PLATE.size)
# Largest flower in bloom, including rocking petals above and roots and leaves below.
const FLOWER_FOOTPRINT := Rect2(-38,-42,76,99)
const POND_SPACE_VERSION := 5
const PLANT_CLEARANCE := 24.0
# The ripe or shaken tuft spreads past the husk only above its socket.
const FIBER_TUFT := Rect2(-32,-26,64,22)

# One blue flower in the third cluster. Its normal seeded position and supply are preserved.
const GUARD_FLOWER_ID := 8
const GUARD_MATERIAL_ID := 2 # One branch-site yield travels with the gnat.
const GUARD_MAX_HP := 3
const GUARD_NOTICE := 165.0
const GUARD_PERCH := Vector2(-38,-28)
const GUARD_TIMES := {"warn":0.7, "sweep":0.35, "recover":1.2, "flee":0.5}
const OLD_GUARD_TIMES := {"warn":0.8, "sweep":0.5, "recover":2.8, "flee":0.5, "away":6.0, "return":0.75}
const GUARD_DRIFT_SECONDS := 0.35

var guard_state := "none"
var guard_hp := GUARD_MAX_HP
var guard_hurt_left := 0.0
var _guard_protection := 0.0
var _guard_contacted := false
var _guard_owns_site := false
var _guard_husk_anchor := Vector2.ZERO
var _guard_time := 0.0
var _guard_target := GUARD_PERCH
var _guard_flee_from := Vector2.ZERO
var _guard_flee_side := 1
var supply_rank := 0
var drawing_resin_id := -1
var _beat_shown := false

func configure(area: String,level: int,seed_value: int = 1) -> void:
	super.configure(area,level,seed_value)
	guard_state = "perch" if region == "pond" else "none"
	guard_hp = GUARD_MAX_HP
	guard_hurt_left = 0.0
	_guard_protection = 0.0
	_guard_contacted = false
	_guard_owns_site = region == "pond"
	_guard_target = GUARD_PERCH
	_guard_time = 0.0
	_guard_flee_from = Vector2.ZERO
	_guard_flee_side = 1
	drawing_resin_id = -1
	_beat_shown = false
	layout = RegionalLayout.build(region,false)
	var original := _seeded_flower_sites(layout,trip_seed)
	for i in flowers.size():
		flowers[i].p = original[i]*RegionalLayout.GROUND_SCALE
		flowers[i].enabled = true
	p *= RegionalLayout.GROUND_SCALE
	for item in materials:
		item.enabled = true
		item.anchor *= RegionalLayout.GROUND_SCALE
		item.p = item.anchor
	layout = RegionalLayout.expand(layout)
	if region == "pond":
		# Reproduce the 0.32.1 sites first. Only move flowers that still crowd a host.
		_clear_pond_flowers(flowers,layout,[JAR_RECT])
		_clear_pond_flowers(flowers,layout,_pond_obstacles(layout),32)
		_guard_husk_anchor = _place_guard_husk()
	supply_rank = 0
	set_supply_rank(0)

# Reproduce the original seeded layout before moving only sites that cover the painted pot.
static func _seeded_flower_sites(coast: Dictionary,seed_value: int) -> Array[Vector2]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value*713+41
	var placed: Array[Vector2] = []
	for i in Layout.CLUSTER_X.size()*3:
		var cluster: int = i/3
		var x: float = Layout.CLUSTER_X[cluster]
		var edge_index := 0 if x <= coast.nodes[1].p.x else 1 if x <= coast.nodes[2].p.x else 2
		var a: Vector2 = coast.nodes[edge_index].p
		var b: Vector2 = coast.nodes[edge_index+1].p
		var center := a.lerp(b,(x-a.x)/(b.x-a.x))
		var best := center
		var best_gap := -1.0
		for attempt in 80:
			var candidate := center+Vector2(rng.randf_range(-76,76),rng.randf_range(-175,175))
			if not Layout.walkable(coast,candidate,62): continue
			var gap := INF
			for other in placed: gap = minf(gap,candidate.distance_to(other))
			if gap > best_gap:
				best = candidate
				best_gap = gap
			if gap >= 112: break
		placed.append(best)
	return placed

static func _pond_obstacles(coast: Dictionary) -> Array[Rect2]:
	var obstacles: Array[Rect2] = [JAR_RECT]
	for spawn in coast.material_spawns:
		var maturity := RegionalLayout.material_scale(spawn.band)
		var span := RegionalLayout.FIBER_SPAN*maturity
		obstacles.append(Rect2(spawn.p-span*RegionalLayout.FIBER_SOCKET,span).grow(PLANT_CLEARANCE))
		obstacles.append(Rect2(spawn.p+FIBER_TUFT.position*maturity,FIBER_TUFT.size*maturity).grow(PLANT_CLEARANCE))
	return obstacles

static func _overlaps_obstacle(at: Vector2,obstacles: Array[Rect2]) -> bool:
	var plant := Rect2(at+FLOWER_FOOTPRINT.position,FLOWER_FOOTPRINT.size)
	for obstacle in obstacles:
		if plant.intersects(obstacle,true): return true
	return false

static func _clear_pond_flowers(sites: Array,coast: Dictionary,obstacles: Array[Rect2],directions := 16) -> void:
	for flower in sites:
		if _overlaps_obstacle(flower.p,obstacles):
			flower.p = _nearby_open_ground(flower,sites,coast,obstacles,directions)

static func _nearby_open_ground(flower: Dictionary,sites: Array,coast: Dictionary,obstacles: Array[Rect2],directions: int) -> Vector2:
	var best: Vector2 = coast.nodes[1].p
	var best_gap := -1.0
	# Expand beyond the local search only if every nearby candidate was obstructed.
	var rings := ceili(coast.bounds.size.length()/32.0)
	for ring in range(1,rings+1):
		if ring > 10 and best_gap >= 0: break
		for spoke in directions:
			var offset := Vector2.DOWN.rotated(spoke*TAU/directions)*(ring*32.0)
			var at: Vector2 = flower.p + offset
			if _overlaps_obstacle(at,obstacles) or at.distance_to(coast.nodes[0].p)<150.0: continue
			var gap := INF
			for other in sites:
				if other != flower: gap = minf(gap,at.distance_squared_to(other.p))
			if gap <= best_gap or not Layout.walkable(coast,at,62): continue
			best = at
			best_gap = gap
			if gap >= 112.0*112.0: return at
	return best

static func active_flower(id: int,rank: int) -> bool:
	return rank == 2 or id in INITIAL_SITES or (rank == 1 and id in MIDDLE_EXTRA)

static func active_material(id: int,rank: int) -> bool:
	return rank == 2 or id in [0,2,4] or (rank == 1 and id == 1)

func set_supply_rank(rank: int) -> void:
	supply_rank = clampi(rank,0,2)
	for f in flowers:
		f.erase("nectar_wait")
		f.enabled = active_flower(int(f.id),supply_rank)
		if f.enabled:
			_initial_phase(f,float([0,5,12,18][int(f.id)%4]),false)
		else:
			f.phase = "empty"
			f.phase_time = 0.0
			f.phase_duration = FLOWER_DURATIONS.empty
			f.stock = 0
			f.progress = 0.0
	for item in materials:
		item.erase("resin_draw")
		item.enabled = active_material(int(item.id),supply_rank)
		if item.enabled:
			_initial_phase(item,6.0 if int(item.id) == 1 else 25.0 if int(item.id) in [3,5] else 0.0,true)
		else:
			item.phase = "empty"
			item.phase_time = 0.0
			item.phase_duration = MATERIAL_DURATIONS.empty
			item.hits = 0
			item.dropped = false
			item.taken = false
			item.stun = 0.0

	if _guard_owns_site:
		var reserved := materials[GUARD_MATERIAL_ID]
		reserved.phase = "empty"
		reserved.phase_time = 0.0
		reserved.phase_duration = MATERIAL_DURATIONS.empty

func material_host_anchor(item: Dictionary) -> Vector2:
	if _guard_owns_site and item.id == GUARD_MATERIAL_ID: return _guard_husk_anchor
	return item.anchor

func _place_guard_husk() -> Vector2:
	# Place the empty seed socket near the carrier. Keep all seeded flower sites
	# clear so a later abundance rank cannot grow a blossom through the stalk.
	var perch: Vector2 = flowers[GUARD_FLOWER_ID].p + GUARD_PERCH
	var obstacles := _pond_obstacles(layout)
	obstacles.append(Rect2(perch-Vector2(23,17),Vector2(46,34)))
	for flower in flowers:
		obstacles.append(Rect2(Vector2(flower.p)+FLOWER_FOOTPRINT.position,FLOWER_FOOTPRINT.size).grow(5))
	var span: Vector2 = RegionalLayout.FIBER_SPAN*RegionalLayout.material_scale(materials[GUARD_MATERIAL_ID].band)
	for ring in range(1,18):
		for spoke in 16:
			var at := perch + Vector2.LEFT.rotated(spoke*TAU/16.0)*(ring*16.0)
			var body := Rect2(at-span*RegionalLayout.FIBER_SOCKET,span)
			if obstacles.any(func(occupied: Rect2): return occupied.intersects(body,true)): continue
			var root := body.position + span*Vector2(.65,.99)
			if Layout.walkable(layout,root,12.0) and Layout.walkable(layout,at,5.0): return at
	return materials[GUARD_MATERIAL_ID].anchor

func guard_carries_fiber() -> bool:
	return _guard_owns_site and guard_hp > 0

func guard_warning_direction() -> Vector2:
	var direction := GUARD_PERCH.direction_to(_guard_target)
	return Vector2.RIGHT if direction.is_zero_approx() else direction

func guard_ratio() -> float:
	return _guard_time / float(GUARD_TIMES[guard_state]) if GUARD_TIMES.has(guard_state) else 0.0

func guard_position() -> Vector2:
	if region != "pond" or flowers.is_empty(): return Vector2.ZERO
	var anchor: Vector2 = flowers[GUARD_FLOWER_ID].p
	var t := guard_ratio()
	var offset := GUARD_PERCH
	match guard_state:
		"warn":
			offset -= guard_warning_direction()*sin(t*PI)*5.0
		"sweep":
			offset = GUARD_PERCH.lerp(_guard_target,t)
		"recover":
			offset = _guard_target.lerp(GUARD_PERCH,smoothstep(0.30,1.0,t))
		"flee","away":
			offset = _guard_flee_from + Vector2(_guard_flee_side*98.0,-62.0)*(t*(2.0-t) if guard_state=="flee" else 1.0)
	return anchor + offset

func guard_facing() -> float:
	if guard_state in ["flee","away"]: return float(_guard_flee_side)
	var facing := -guard_warning_direction().x if guard_state == "recover" else guard_warning_direction().x
	return -1.0 if facing < 0.0 else 1.0

func guard_blocks(id: int) -> bool:
	return guard_state == "sweep" and id == GUARD_FLOWER_ID and flowers[id].stock > 0

func _warn_guard() -> void:
	var flower_at: Vector2 = flowers[GUARD_FLOWER_ID].p
	var from := flower_at+GUARD_PERCH
	var direction := from.direction_to(p)
	if direction.is_zero_approx(): direction = Vector2.RIGHT
	var travel := minf(from.distance_to(p)+15.0,GUARD_NOTICE+GUARD_PERCH.length())
	var end := from
	# Stop at the first bank. A locked straight attack never slides around a bend.
	for n in range(1,ceili(travel/6.0)+1):
		var at := from+direction*minf(n*6.0,travel)
		if not Layout.walkable(layout,at,5): break
		end = at
	_guard_target = end-flower_at
	_guard_time = 0.0
	_guard_contacted = false
	guard_state = "warn"

func _after_movement(previous: Vector2, dt: float) -> void:
	var immune_at_start := _guard_protection
	guard_hurt_left = maxf(0.0,guard_hurt_left-dt)
	_guard_protection = maxf(0.0,_guard_protection-dt)
	var landed := p
	var used := 0.0
	while used < dt-0.000001:
		if guard_state in ["none","away"]: return
		if guard_state == "perch":
			var flower := flowers[GUARD_FLOWER_ID]
			if flower.stock > 0 and p.distance_squared_to(flower.p) <= GUARD_NOTICE * GUARD_NOTICE and clear_line(guard_position(),p):
				_warn_guard()
			return
		var duration := float(GUARD_TIMES[guard_state])
		var slice := minf(dt-used,duration-_guard_time)
		var start := guard_position()
		_guard_time += slice
		if guard_state == "sweep" and not _guard_contacted and used+slice > immune_at_start:
			# Clip both trajectories to the same vulnerable part of the sweep,
			# including a partial first or final segment on a state transition.
			var begin := maxf(used,immune_at_start)
			var finish := used+slice
			var tip := guard_position()
			var gnat_start := start.lerp(tip,(begin-used)/slice)
			var bee_start := previous.lerp(landed,begin/dt)
			var bee_end := previous.lerp(landed,finish/dt)
			if Layout.segment_distance(Vector2.ZERO,bee_start-gnat_start,bee_end-tip) <= BODY+4.0:
				_guard_contacted = true
				_guard_protection = 1.0
				guard_hurt_left = 0.35
				energy = maxf(0.0,energy-3.0)
				p = Layout.move(layout,landed,guard_warning_direction()*35.0,BODY)
				_event("guard_contact",GUARD_FLOWER_ID)
				events[-1].world_target = tip
				last_action = "被小蚊撞开，体力 −3"
		used += slice
		if _guard_time + 0.000001 < duration: return
		_guard_time = 0.0
		match guard_state:
			"warn": guard_state = "sweep"
			"sweep": guard_state = "recover"
			"recover": guard_state = "perch"
			"flee": guard_state = "away"

func _harvest_targets() -> Array[int]:
	if not guard_blocks(GUARD_FLOWER_ID) or GUARD_FLOWER_ID not in _locked: return _locked
	var working := _locked.duplicate()
	working.erase(GUARD_FLOWER_ID)
	if working.is_empty(): last_action = "小蚊掠过，花心在晃"
	return working

func _supply(dt: float) -> void:
	var rate: float = [0.5,1.0/1.4,1.0][supply_rank]
	for f in flowers:
		if not f.enabled: continue
		_advance_life(f,dt*rate if f.phase in ["empty","bud"] else dt*OPEN_FLOWER_AGE_RATE,false)
		if f.has("nectar_wait"):
			f.nectar_wait -= dt
			if f.nectar_wait <= 0.00001:
				f.erase("nectar_wait")
				f.stock = 1
	for i in materials.size():
		var item: Dictionary = materials[i]
		if not item.enabled: continue
		if _guard_owns_site and i == GUARD_MATERIAL_ID:
			if item.dropped:
				_advance_life(item,dt,true)
				if item.dropped:
					var t := clampf(float(item.phase_time)/GUARD_DRIFT_SECONDS,0.0,1.0)
					item.p = Vector2(item.drop_origin).lerp(item.drop_end,smoothstep(0.0,1.0,t))
			continue
		_advance_life(item,dt*rate if item.phase in ["empty","bud"] else dt,true)
		if item.dropped or not available(item): continue
		item.stun = maxf(0,float(item.stun)-dt)
		if float(item.stun) > 0: continue
		# Attached seed heads and bark seams stay on their host.
		item.p = item.anchor

static func shell_strength(item: Dictionary) -> int:
	return 1 if item.band == "near" else 2

func resin_open(item: Dictionary) -> bool:
	return region == "violet" and available(item) and not item.dropped and item.hits >= shell_strength(item)

func nearby_material(radius: float, opened_only := false) -> Dictionary:
	var best := {}
	var best_rank := -1
	var shortest := INF
	for item in materials:
		if not item.enabled or (opened_only and not resin_open(item)): continue
		if _guard_owns_site and item.id == GUARD_MATERIAL_ID and not item.dropped: continue
		var distance_sq := p.distance_squared_to(item.p)
		if distance_sq > radius*radius: continue
		var rank := 2 if resin_open(item) and distance_sq<=RESIN_REACH*RESIN_REACH else 1 if available(item) else 0
		if rank < best_rank or (rank == best_rank and distance_sq >= shortest): continue
		if clear_line(p,item.p):
			shortest = distance_sq
			best_rank = rank
			best = item
	return best

func material_for_hint() -> Dictionary:
	var item := nearby_material(stats.pulse_radius())
	if item.is_empty() or cargo >= capacity(): return item
	for index in _locked:
		if _flower_in_reach(index): return {}
	var distance_sq := p.distance_squared_to(item.p)
	if resin_open(item) and distance_sq<=RESIN_REACH*RESIN_REACH: return item
	for flower in flowers:
		if flower.stock>0 and (not available(item) or p.distance_squared_to(flower.p)<distance_sq) and _flower_in_reach(int(flower.id)):
			return {}
	return item

func _after_nectar_picked(flower: Dictionary) -> void:
	flower.stock = 0
	flower.progress = 0.0
	flower.nectar_wait = NECTAR_SECONDS[supply_rank]

func nectar_fill(flower: Dictionary) -> float:
	if int(flower.stock)>0: return 1.0
	if not flower.has("nectar_wait"): return 0.0
	return clampf(1.0-float(flower.nectar_wait)/float(NECTAR_SECONDS[supply_rank]),0.0,1.0)

func _valid_flower_stock(flower: Dictionary) -> bool:
	if flower.has("nectar_wait"):
		return available(flower) and flower.stock == 0 and flower.progress == 0 and _number(flower.nectar_wait) and flower.nectar_wait > 0 and flower.nectar_wait <= 20
	return super._valid_flower_stock(flower)

func _enter_phase(item: Dictionary, state: String, material: bool) -> void:
	super._enter_phase(item,state,material)
	if not material and item.has("nectar_wait"):
		if state == "fading": item.stock = 0
		else: item.erase("nectar_wait")
	if material and state != "fading":
		item.erase("resin_draw")
		item.erase("drop_origin")
		item.erase("drop_end")

func _can_pickup_drop(item: Dictionary) -> bool:
	if item.has("drop_origin") and item.phase_time < GUARD_DRIFT_SECONDS: return false
	return super._can_pickup_drop(item)

func _event(kind: String, id: int) -> void:
	super._event(kind,id)
	if kind in ["material_hit","material_picked","material_dropped"]:
		events[-1].world_target = materials[id].p

func _pulse(aim: Vector2) -> void:
	if pulse_left > 0.0 or energy <= 2.0: return
	var direction := face if aim.is_zero_approx() or not aim.is_finite() else aim.normalized()
	var selected := {}
	var shortest: float = stats.pulse_radius() * stats.pulse_radius()
	for item in materials:
		if not item.enabled or item.dropped or not available(item) or resin_open(item): continue
		var offset: Vector2 = item.p - p
		var distance_sq := offset.length_squared()
		if distance_sq > shortest or (distance_sq > 0.001 and direction.dot(offset.normalized()) < 0.5): continue
		if not clear_line(p,item.p): continue
		selected = item
		shortest = distance_sq
	var hit_guard := false
	var guard_at := Vector2.ZERO
	if guard_state in ["perch","warn","sweep","recover"]:
		guard_at = guard_position()
		var to_guard := guard_at - p
		var distance_sq := to_guard.length_squared()
		hit_guard = distance_sq <= shortest and (distance_sq <= 0.001 or direction.dot(to_guard.normalized()) >= 0.5) and clear_line(p,guard_at)
	if selected.is_empty() and not hit_guard:
		if not _beat_shown:
			_event("pulse_empty",-1)
			events[-1].direction = direction
			_beat_shown = true
		return
	_beat_shown = true
	face = direction
	energy -= 2.0
	pulse_left = 0.55
	pulse_flash = 0.18
	if hit_guard:
		guard_hp -= 1
		_event("guard_hit",GUARD_FLOWER_ID)
		events[-1].world_target = guard_at
		if guard_hp == 0:
			_guard_flee_from = guard_at - Vector2(flowers[GUARD_FLOWER_ID].p)
			_guard_flee_side = -1 if direction.x < 0 else 1
			guard_state = "flee"
			_guard_time = 0.0
			_event("guard_defeated",GUARD_FLOWER_ID)
			events[-1].world_target = guard_at
			if _guard_owns_site:
				var item := materials[GUARD_MATERIAL_ID]
				item.dropped = true
				item.phase = "fading"
				item.phase_time = 0.0
				item.phase_duration = DROP_SECONDS
				item.drop_origin = guard_at
				item.drop_end = Layout.move(layout,guard_at,direction*TUFT_DRIFT,5)
				item.p = guard_at
				_event("material_dropped",GUARD_MATERIAL_ID)
			last_action = "小蚊逃走了，飞近接绒" if _guard_owns_site else "小蚊逃走，花心空出来了"
		else:
			if guard_state == "perch": _warn_guard()
			last_action = "振翅击中小蚊"
		return
	selected.stun = 0.42
	if selected.phase == "fading":
		# Disturbed bark and an almost-ripe head give enough time to finish the action.
		selected.phase_time = minf(selected.phase_time,selected.phase_duration-3.0)
	var required := shell_strength(selected)
	selected.hits = mini(required, int(selected.hits) + (2 if "beat" in stats.owned else 1))
	_event("material_hit",selected.id)
	if selected.hits < required:
		last_action = "种穗已经裂开" if region == "pond" else "树皮已经松动"
		return
	if region == "violet":
		_event("material_opened",selected.id)
		last_action = "树脂已露出，贴近并持续采集"
		return
	selected.dropped = true
	selected.phase = "fading"
	selected.phase_time = 0.0
	selected.phase_duration = DROP_SECONDS
	# The tuft can be caught near the lee side of the ear, never over an impassable shore.
	selected.p = Layout.move(layout,selected.anchor,direction * TUFT_DRIFT,5)
	_event("material_dropped",selected.id)
	last_action = "材料已松落，靠近拾取"

func step(delta: float, motion: Vector2, collect: bool, space_held: bool = false, pulse: bool = false, aim := Vector2.ZERO, entry_pressed := false) -> void:
	drawing_resin_id = -1
	if not pulse: _beat_shown = false
	super.step(delta,motion,collect,space_held,pulse,aim,entry_pressed)

func _harvest(dt: float) -> void:
	if guard_hurt_left > 0.0: return
	var source := nearby_material(RESIN_REACH,true)
	if not source.is_empty() and cargo < capacity():
		for index in _locked:
			if _flower_in_reach(index):
				super._harvest(dt)
				return
	if source.is_empty():
		super._harvest(dt)
		return
	_locked.clear()
	drawing_resin_id = source.id
	last_action = "正在收树脂"
	var drawn := float(source.get("resin_draw",0.0)) + dt
	if drawn < RESIN_SECONDS - 0.00001:
		source.resin_draw = drawn
		return
	material_count += 1
	_event("material_picked",source.id)
	_enter_phase(source,"empty",true)
	source.taken = true
	drawing_resin_id = -1
	last_action = "树脂 +1"

func snapshot() -> Dictionary:
	var result := super.snapshot()
	result.population_version = 1
	result.space_version = POND_SPACE_VERSION if region == "pond" else 4
	result.supply_rank = supply_rank
	if region == "pond":
		result.guard = {"version":2,"state":guard_state,"time":_guard_time,"hp":guard_hp,
			"owns_site":_guard_owns_site,"target":_guard_target,"contacted":_guard_contacted,
			"hurt_left":guard_hurt_left,"protection":_guard_protection,
			"flee_from":_guard_flee_from,"flee_side":_guard_flee_side}
	return result

func restore(data: Variant, allow_gate_arrival := false) -> bool:
	if not data is Dictionary or data.get("population_version") != 1 or data.get("supply_rank") not in [0,1,2]: return false
	if not data.get("flowers") is Array or not data.get("materials") is Array: return false
	for i in data.flowers.size():
		var f = data.flowers[i]
		if not f is Dictionary or not f.get("p") is Vector2: return false
		if not f.get("enabled") is bool or f.enabled != active_flower(i,int(data.supply_rank)): return false
		if f.has("nectar_wait") and (not _number(f.nectar_wait) or f.nectar_wait > NECTAR_SECONDS[int(data.supply_rank)]): return false
		if not f.enabled and (f.get("phase") != "empty" or f.get("phase_time") != 0 or f.get("stock") != 0): return false
	for i in data.materials.size():
		var item = data.materials[i]
		if not item is Dictionary or not item.get("enabled") is bool or item.enabled != active_material(i,int(data.supply_rank)): return false
		if item.has("resin_draw"):
			if not _number(item.resin_draw) or item.resin_draw < 0.0 or item.resin_draw >= RESIN_SECONDS: return false
			if data.get("region") != "violet" or not item.enabled or item.get("dropped") != false or item.get("phase") not in ["ripe","fading"]: return false
			if not item.get("hits") is int or not item.has("band") or item.hits < shell_strength(item): return false
		if not item.enabled and (item.get("phase") != "empty" or item.get("phase_time") != 0 or item.get("taken") != false): return false
	var version = data.get("space_version",1)
	if version not in [1,2,3,4,POND_SPACE_VERSION] or data.get("region") not in ["pond","violet"]: return false
	if not data.get("p") is Vector2 or not data.p.is_finite(): return false
	var previous_position: Vector2 = data.p
	if version == 1:
		data = data.duplicate(true)
		data.p *= RegionalLayout.GROUND_SCALE
		for flower in data.flowers:
			if not flower.get("p") is Vector2: return false
			flower.p *= RegionalLayout.GROUND_SCALE
		for item in data.materials:
			if not item.get("anchor") is Vector2 or not item.get("p") is Vector2: return false
			var offset: Vector2 = item.p - item.anchor
			item.anchor *= RegionalLayout.GROUND_SCALE
			item.p = item.anchor + offset
		if data.get("trace") is Array:
			for point in data.trace:
				if point is Dictionary and _number(point.get("x")) and _number(point.get("y")):
					point.x *= RegionalLayout.GROUND_SCALE
					point.y *= RegionalLayout.GROUND_SCALE
	if version < 3 and data.p.x < RegionalLayout.WEST_JOIN+BODY:
		var old_coast := RegionalLayout.build(data.region,false)
		if version == 2: old_coast = RegionalLayout.expand(old_coast,false)
		if not Layout.walkable(old_coast,previous_position,BODY): return false
		var next_coast := RegionalLayout.build(data.region)
		if not Layout.walkable(next_coast,data.p,BODY):
			# Approach the old position from the safe entrance. Preserve the nearest
			# reachable shore point and all non-spatial trip and inventory state.
			data = data.duplicate()
			var entry: Vector2 = next_coast.nodes[0].p
			data.p = Layout.move(next_coast,entry,data.p-entry,BODY)
	if version < POND_SPACE_VERSION and data.region == "pond":
		if not data.get("trip_seed") is int or data.trip_seed < 1: return false
		var coast := RegionalLayout.build("pond",false)
		var original := _seeded_flower_sites(coast,data.trip_seed)
		if data.flowers.size() != original.size(): return false
		var historical: Array[Dictionary] = []
		for i in original.size():
			historical.append({"id":i,"p":original[i]*RegionalLayout.GROUND_SCALE})
		coast = RegionalLayout.expand(coast)
		if version == 4: _clear_pond_flowers(historical,coast,[JAR_RECT])
		for i in historical.size():
			if data.flowers[i].p != historical[i].p: return false
		data = data.duplicate(true)
		if version < 4: _clear_pond_flowers(data.flowers,coast,[JAR_RECT])
		_clear_pond_flowers(data.flowers,coast,_pond_obstacles(coast),32)
	var guard: Dictionary = {}
	if data.has("guard"):
		if data.region != "pond" or not data.guard is Dictionary: return false
		guard = data.guard
		if not _valid_guard(guard): return false
	if not super.restore(data,allow_gate_arrival): return false
	if region == "pond":
		if guard.has("version"):
			guard_state = guard.state
			guard_hp = guard.hp
			_guard_time = guard.time
			_guard_target = guard.target
			_guard_contacted = guard.contacted
			guard_hurt_left = guard.hurt_left
			_guard_protection = guard.protection
			_guard_flee_from = guard.flee_from
			_guard_flee_side = guard.flee_side
			_guard_owns_site = guard.owns_site
		else:
			# Preserve the original host, including loose/taken/regrowing yields. The
			# carrier starts on the next departure, never by confiscating a legacy crop.
			_guard_owns_site = false
			if guard.get("state","perch") in ["flee","away","return"]:
				guard_state = "away"
				guard_hp = 0
	supply_rank = int(data.supply_rank)
	return true

static func _valid_guard(guard: Dictionary) -> bool:
	var legacy := not guard.has("version")
	var times := OLD_GUARD_TIMES if legacy else GUARD_TIMES
	if not guard.get("state") is String: return false
	if not _number(guard.get("time")) or guard.time < 0: return false
	if times.has(guard.state):
		if guard.time >= times[guard.state]: return false
	elif guard.state not in (["perch"] if legacy else ["perch","away"]) or guard.time != 0: return false
	if not guard.get("flee_from") is Vector2 or not guard.flee_from.is_finite(): return false
	if guard.flee_from.length() > (65.0 if legacy else 270.0): return false
	if not guard.get("flee_side") is int or guard.flee_side not in [-1,1]: return false
	if legacy: return true
	if guard.version != 2 or not guard.get("hp") is int or guard.hp < 0 or guard.hp > GUARD_MAX_HP: return false
	if (guard.hp == 0) != (guard.state in ["flee","away"]): return false
	if not guard.get("owns_site") is bool or not guard.get("contacted") is bool: return false
	if not guard.get("target") is Vector2 or not guard.target.is_finite() or guard.target.distance_to(GUARD_PERCH)>213.0: return false
	if not _number(guard.get("hurt_left")) or guard.hurt_left < 0 or guard.hurt_left > 0.35: return false
	return _number(guard.get("protection")) and guard.protection >= guard.hurt_left and guard.protection <= 1.0

func _valid_material_position(item: Dictionary, data: Dictionary) -> bool:
	var guard: Dictionary = data.get("guard",{})
	var assigned: bool = data.region == "pond" and guard.get("version") == 2 and guard.get("owns_site",false) == true and item.id == GUARD_MATERIAL_ID
	if not assigned or not item.dropped:
		if item.has("drop_origin") or item.has("drop_end"): return false
		if assigned and (item.phase != "empty" or item.phase_time != 0.0 or item.p != item.anchor or (guard.hp > 0 and item.taken)): return false
		return super._valid_material_position(item,data)
	if guard.hp != 0 or not item.get("drop_origin") is Vector2 or not item.get("drop_end") is Vector2: return false
	if not item.drop_origin.is_finite() or not item.drop_end.is_finite() or not _number(item.phase_time): return false
	var start: Vector2 = data.flowers[GUARD_FLOWER_ID].p + guard.flee_from
	if not start.is_equal_approx(item.drop_origin) or start.distance_to(item.drop_end)>TUFT_DRIFT+.01: return false
	var t := clampf(float(item.phase_time)/GUARD_DRIFT_SECONDS,0.0,1.0)
	return Vector2(item.p).is_equal_approx(start.lerp(item.drop_end,smoothstep(0.0,1.0,t)))
