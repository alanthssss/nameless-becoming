extends "res://region_greybox/model.gd"
## Potential sites are spread through the meadow; undiscovered fertility is
## absent from the scene, not represented by empty collectible markers.
const RegionalLayout = preload("res://region_game/layout.gd")
const INITIAL_SITES := [0,3,6,8,10,12,15,18,20,22,24,26,28,30,32,34]
const MIDDLE_EXTRA := [1,4,7,13,16,21,27,33]
const NECTAR_SECONDS := [20.0,14.0,10.0]
const OPEN_FLOWER_AGE_RATE := 0.45
const FieldSkills = preload("res://region_game/field_skills.gd")
const Guard = preload("res://region_game/regional_guard.gd")
const DRIFT_SECONDS := 0.35
const DROP_DRIFT := 24.0
# Retained for validating pre-0.33 saved fields.
const RESIN_SECONDS := 0.8
# Pixel registration in a 970×561 proof of the entire pond painting, including the handle.
const JAR_RECT := Rect2(RegionalLayout.PLATE.position + Vector2(93,161)/Vector2(970,561)*RegionalLayout.PLATE.size,
		Vector2(64,79)/Vector2(970,561)*RegionalLayout.PLATE.size)
# Largest flower in bloom, including rocking petals above and roots and leaves below.
const FLOWER_FOOTPRINT := Rect2(-38,-42,76,99)
const POND_SPACE_VERSION := 5
const JAR_FLOWERS := [0, 3]
const VIOLET_ENTRY_FLOWER := 0
const NEIGHBOR_GAP := 112.0
# The gate and an upgraded gather radius must not overlap on the last flight step.
const RETURN_CLEARANCE := 295.0
const PLANT_CLEARANCE := 24.0
# The ripe or shaken tuft spreads past the husk only above its socket.
const FIBER_TUFT := Rect2(-32,-26,64,22)

const GUARD_FLOWER_ID := 8
const GUARD_MATERIAL_ID := 2
const OLD_GUARD_TIMES := {"warn":0.8,"sweep":0.5,"recover":2.8,"flee":0.5,"away":6.0,"return":0.75}
var guards: Array[Guard] = []
var guard_hurt_left := 0.0
var _guard_protection := 0.0
var supply_rank := 0
var landmark_sites := true
var _beat_shown := false
var harvest_needs_release := false
var skills := FieldSkills.new()
var flower_bay := false
var fork_charge := 0.0
var _charged_strike := false

# A flight manoeuvre can specify this tick's velocity. It still passes through
# the normal ground, hedge, interaction, stamina and rescue steps.
var manoeuvre_velocity: Variant = null

func cruise_velocity(motion: Vector2,dt: float) -> Vector2:
	if manoeuvre_velocity is Vector2 and not charging: return manoeuvre_velocity
	return super.cruise_velocity(motion,dt)

var capacity_bonus := 0
var save_capacity := 0
var special_allowance := Callable()

func capacity() -> int: return super.capacity()+capacity_bonus

func harvest_capacity(twin: bool,flower_id := -1) -> int:
	if flower_id<0 and special_allowance.is_valid():
		if not _locked.is_empty(): flower_id=_locked.front()
		else:
			var nearest := INF
			for f in flowers:
				var distance := p.distance_squared_to(f.p)
				if f.enabled and f.stock>0 and distance<nearest and not guard_blocks(f.id) and clear_line(p,f.p):
					flower_id=f.id
					nearest=distance
	return capacity() + (int(special_allowance.call(twin,flower_id)) if special_allowance.is_valid() else 0)

func _saved_capacity(candidate: RefCounted) -> int:
	return maxi(save_capacity,super._saved_capacity(candidate))

func configure(area: String, level: int, seed_value: int = 1) -> void:
	_configure_trip(area,level,seed_value,true)

func _configure_for_snapshot(data: Dictionary) -> void:
	_configure_trip(data.region,data.growth,data.trip_seed,data.get("landmark_sites",false),data.get("flower_bay",false))

func _configure_trip(area: String, level: int, seed_value: int, with_landmarks: bool, with_bay := false) -> void:
	super.configure(area,level,seed_value)
	landmark_sites = with_landmarks
	flower_bay = with_bay
	skills = FieldSkills.new()
	fork_charge = 0.0
	guard_hurt_left = 0
	_guard_protection = 0
	_beat_shown = false
	harvest_needs_release = false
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
	if landmark_sites: _place_landmark_flowers()
	if flower_bay: skills.place_bay(self)
	if region in ["forest","hedge"]: skills.place_habitats(self)
	supply_rank = 0
	set_supply_rank(0)

func _place_landmark_flowers() -> void:
	var reserved: Array = JAR_FLOWERS if region == "pond" else [VIOLET_ENTRY_FLOWER]
	var obstacles: Array[Rect2] = []
	if region == "pond":
		# Two blue flowers at the foot of the painted jar share a hover position.
		flowers[JAR_FLOWERS[0]].p = JAR_RECT.end + Vector2(26,61)
		flowers[JAR_FLOWERS[1]].p = JAR_RECT.end + Vector2(152,96)
		obstacles = _pond_obstacles(layout)
	else:
		# Leave the return gate before gathering. Birds still guard the deeper slope.
		flowers[VIOLET_ENTRY_FLOWER].p = layout.nodes[0].p + Vector2(294,50)
	for flower in flowers:
		if flower.id in reserved: continue
		for id in reserved:
			if flower.p.distance_to(flowers[id].p) < NEIGHBOR_GAP:
				flower.p = _nearby_open_ground(flower,flowers,layout,obstacles,32,RETURN_CLEARANCE)
				break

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

static func _nearby_open_ground(flower: Dictionary,sites: Array,coast: Dictionary,obstacles: Array[Rect2],directions: int,entry_clearance := 150.0) -> Vector2:
	var best: Vector2 = coast.nodes[1].p
	var best_gap := -1.0
	# Expand beyond the local search only if every nearby candidate was obstructed.
	var rings := ceili(coast.bounds.size.length()/32.0)
	for ring in range(1,rings+1):
		if ring > 10 and best_gap >= 0: break
		for spoke in directions:
			var offset := Vector2.DOWN.rotated(spoke*TAU/directions)*(ring*32.0)
			var at: Vector2 = flower.p + offset
			if _overlaps_obstacle(at,obstacles) or at.distance_to(coast.nodes[0].p)<entry_clearance: continue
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
	if not flower_bay and region == "pond" and ("petal_trace1" in stats.owned or "reed_flick1" in stats.owned):
		flower_bay = true
		skills.place_bay(self)
	for f in flowers:
		f.erase("nectar_wait")
		f.enabled = active_flower(int(f.id),supply_rank)
		if f.enabled:
			var offset := float([0,5,12,18][int(f.id)%4])
			if landmark_sites and region == "pond" and f.id == JAR_FLOWERS[1]: offset = 5.0
			if flower_bay and f.id in FieldSkills.BAY_FLOWERS: offset = 0.0
			_initial_phase(f,offset,false)
		else:
			f.phase = "empty"
			f.phase_time = 0.0
			f.phase_duration = FLOWER_DURATIONS.empty
			f.stock = 0
			f.progress = 0.0
	guards.clear()
	for item in materials:
		item.enabled = active_material(item.id,supply_rank)
		_clear_material(item)
		guards.append(Guard.new(item.id,region=="violet",self))

func _clear_material(item: Dictionary) -> void:
	item.phase = "empty"
	item.phase_time = 0.0
	item.phase_duration = MATERIAL_DURATIONS.empty
	item.p = item.anchor
	item.dropped = false
	item.taken = false
	item.hits = 0
	item.stun = 0.0
	for key in ["resin_draw","drop_origin","drop_end"]: item.erase(key)

func guard_contact(guard: Guard) -> void:
	if _guard_protection>0: return
	_guard_protection = 1.0
	guard_hurt_left = 0.35
	energy = maxf(0,energy-3)
	p = Layout.move(layout,p,guard.direction()*35,BODY)
	guard_event("guard_contact",guard,guard.position())
	last_action = "被"+guard.name_text()+"撞开，体力 −3"

func guard_event(kind: String, guard: Guard, at: Vector2) -> Dictionary:
	_event(kind,guard.flower)
	events[-1].world_target = at
	return events[-1]

func flight_hedges() -> Array[Rect2]:
	var walls: Array[Rect2]=[]
	if region!="hedge" or layout.is_empty(): return walls
	var center: Vector2=layout.nodes[2].p
	for offset in [-112.0,30.0]:
		walls.append(Rect2(center+Vector2(-9,offset),Vector2(18,82)))
	return walls

func flight_blocked(start: Vector2,finish: Vector2,radius := 0.0) -> bool:
	if skills.obstructed(self,start,finish,radius): return true
	for wall in flight_hedges():
		var expanded:=wall.grow(radius)
		if expanded.has_point(finish):return true
		if expanded.has_point(start):continue
		var a:=expanded.position
		var b:=expanded.end
		var corners:=[a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]
		for i in 4:
			if Geometry2D.segment_intersects_segment(start,finish,corners[i],corners[(i+1)%4])!=null:return true
	return false

func _after_movement(previous: Vector2, dt: float) -> void:
	if flight_blocked(previous,p,BODY):
		collision_seconds += dt
		var step_x:=Vector2(p.x,previous.y)
		var step_y:=Vector2(previous.x,p.y)
		p=step_x if not flight_blocked(previous,step_x,BODY) else step_y if not flight_blocked(previous,step_y,BODY) else previous
	var immune := _guard_protection
	guard_hurt_left = maxf(0,guard_hurt_left-dt)
	_guard_protection = maxf(0,_guard_protection-dt)
	var landed := p
	for guard in guards:
		if materials[guard.slot].enabled: guard.advance(self,previous,landed,dt,immune)

func clear_line(a: Vector2,b: Vector2) -> bool:
	return not flight_blocked(a,b) and super.clear_line(a,b)

func guard_blocks(id: int) -> bool:
	var guard := flower_guard(id)
	return guard != null and guard.delay_until<=elapsed and guard.state=="sweep" and flowers[id].stock>0

func flower_guard(id: int) -> Guard:
	var slot := Guard.FLOWERS.find(id)
	return guards[slot] if slot>=0 and slot<guards.size() and materials[slot].enabled else null

func _harvest_targets() -> Array[int]:
	var working: Array[int] = []
	for id in _locked:
		if not guard_blocks(id):
			working.append(id)
	skills.start_progress(self,working)
	return working

func _harvest(dt: float) -> void:
	if guard_hurt_left > 0: return
	if not skills.uses_gather(self):
		skills.manual.clear()
		super._harvest(dt)
		skills.after_manual(self)
		return
	var twin: bool = "twin" in stats.owned
	var slots := 2 if twin else 1
	if not special_allowance.is_valid() and cargo>=capacity():
		last_action = "蜜囊已满，仍可取材料或回入口"
		return
	var working: Array[int] = []
	for id in _locked:
		if working.size()<slots and skills.accepts(self,id,-1 if working.is_empty() else working.front()): working.append(id)
	while working.size()<slots:
		var id := skills.choose_flower(self,working)
		if id < 0: break
		working.append(id)
	if working.size()==1 and skills.available_slots(self,false,working[0])<=0: working.clear()
	if working.size()==2 and skills.available_slots(self,true,working[0])<=1 and skills.available_slots(self,true,working[1])<=1:
		working.resize(1)
		if skills.available_slots(self,false,working[0])<=0: working.clear()
	_locked = working
	working = _harvest_targets()
	if working.is_empty(): return
	if skills.work_id != working.front():
		skills.working_since=elapsed
		skills.work_id=working.front()
		skills.skim_contact=0.0
		skills.work_light=false
	harvest_seconds+=dt
	energy-=1.3*dt
	last_action="采蜜中"
	skills.manual.clear()
	for id in working:
		var f:=flowers[id]
		if skills.available_slots(self,working.size()==2,id)<=0: continue
		var rate: float=skills.prepare_bloom(self,f,working,dt)
		f.progress=minf(1.0,f.progress+dt*stats.harvest_rate()*rate)
		if f.progress < .99999: continue
		cargo+=1
		_event("nectar_picked",id)
		events[-1].twin=working.size()==2
		_after_nectar_picked(f)
		last_action="花蜜 +1"
	skills.after_manual(self)
	skills.last_direction=face

func skill_action(action: String) -> bool:
	if phase!="active": return false
	return skills.action(self,action)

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
	for item in materials:
		if not item.dropped: continue
		_advance_life(item,dt,true)
		if item.dropped and item.has("drop_origin"):
			var t := smoothstep(0,DRIFT_SECONDS,float(item.phase_time))
			item.p = Vector2(item.drop_origin).lerp(item.drop_end,t)

static func shell_strength(item: Dictionary) -> int:
	return 1 if item.band == "near" else 2

func _after_nectar_picked(flower: Dictionary) -> void:
	skills.manual.append(flower.id)
	if not events.is_empty(): events[-1].twin = _locked.size()==2
	empty_harvested_flower(flower)

func empty_harvested_flower(flower: Dictionary) -> void:
	flower.stock = 0
	flower.progress = 0.0
	skills.flower_flags.erase(flower.id)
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
	if not material and state == "empty": skills.flower_flags.erase(item.id)
	if not material and item.has("nectar_wait"):
		if state == "fading": item.stock = 0
		else: item.erase("nectar_wait")
	if material and state != "fading":
		item.erase("resin_draw")
		item.erase("drop_origin")
		item.erase("drop_end")

func _can_pickup_drop(item: Dictionary) -> bool:
	if item.has("drop_origin") and item.phase_time < DRIFT_SECONDS: return false
	return super._can_pickup_drop(item)

func _event(kind: String, id: int) -> void:
	super._event(kind,id)
	if kind in ["material_hit","material_picked","material_dropped"]:
		events[-1].world_target = materials[id].p

func in_pulse_range(guard: Guard) -> bool:
	return materials[guard.slot].enabled and guard.hp>0 and p.distance_to(guard.position())<=stats.pulse_radius() and clear_line(p,guard.position())

func pulse_target(aim: Vector2, excluded: Array = []) -> Guard:
	var direction := face if aim.is_zero_approx() or not aim.is_finite() else aim.normalized()
	var selected: Guard
	var shortest := INF
	for guard in guards:
		if guard in excluded or not in_pulse_range(guard): continue
		var offset := guard.position()-p
		var distance_sq := offset.length_squared()
		if distance_sq>shortest or (distance_sq>0.001 and direction.dot(offset.normalized())<0.5): continue
		selected = guard
		shortest = distance_sq
	return selected

func _pulse(aim: Vector2) -> void:
	if pulse_left>0 or energy<=2: return
	var direction := face if aim.is_zero_approx() or not aim.is_finite() else aim.normalized()
	var power := 2 if "beat" in stats.owned else 1
	var choices := skills.identify(self,aim,_charged_strike)
	var selected: Guard=choices.front() if not choices.is_empty() else null
	if selected==null:
		if not _beat_shown:
			_event("pulse_empty",-1)
			events[-1].direction = direction
			events[-1].power = power
			events[-1].world_target = _empty_pulse_end(direction)
			_beat_shown = true
		return
	_beat_shown = true
	face = direction
	energy -= 2
	pulse_left = 0.55
	pulse_flash = 0.18
	var targets: Array = choices.slice(0,(3 if "fork2" in stats.owned else 2) if _charged_strike else 1)
	var refund := false
	for target in targets:
		var dodged: bool = target.state == "recover" and target.dodged
		skills.hit_guard(self,target,direction,power,target==selected)
		if dodged: target.dodged = false
		refund = refund or dodged
	if refund and "reed_flick1" in stats.owned:
		var amount := 2 if "reed_flick2" in stats.owned else 1
		energy = minf(max_energy(),energy+amount)
		skills.feedback(self,"闪身还击 · 体力 +%d" % amount)
	elif targets.size() > 1:
		skills.feedback(self,"分岔风 · 命中 %d 只" % targets.size())

func _empty_pulse_end(direction: Vector2) -> Vector2:
	var extent: float = stats.pulse_radius()
	var steps := ceili(extent / 8.0)
	var end := p
	for i in range(1, steps + 1):
		var point := p + direction * (extent * i / steps)
		if not Layout.walkable(layout, point, 0.0): break
		end = point
	return end

func take_material(slot: int, at: Vector2) -> void:
	var item := materials[slot]
	if item.taken: return
	_clear_material(item)
	item.taken = true
	material_count += 1
	_event("material_picked",slot)
	events[-1].world_target = at
	events[-1].material_kind = guards[slot].material_kind()
	last_action = {"resin":"画眉羽 +1","silk":"蛛丝 +1","acorn":"橡果 +1","fiber":"蝶粉 +1"}[guards[slot].material_kind()]

func step(delta: float, motion: Vector2, collect: bool, space_held := false, pulse := false, aim := Vector2.ZERO, entry_pressed := false) -> void:
	if phase != "active" or not is_finite(delta) or delta <= 0 or not motion.is_finite(): return
	var strike := pulse
	_charged_strike = false
	if "fork1" in stats.owned:
		strike = not pulse and fork_charge > 0.0
		if strike: _charged_strike = fork_charge >= FieldSkills.FORK_SECONDS
		fork_charge = minf(FieldSkills.FORK_SECONDS, fork_charge + minf(delta,.05)) if pulse and not space_held else 0.0
	if not strike: _beat_shown = false
	skills.remember_motion(motion)
	skills.tick(self,collect)
	# An attack cancels held gathering on a hit, miss or cooldown. The old
	# guard-free TileMap study uses its pulse on reeds and keeps its own rules.
	if not collect or entry_pressed: harvest_needs_release = false
	if (pulse or strike) and collect and not guards.is_empty(): harvest_needs_release = true
	var gather := collect and not harvest_needs_release
	super.step(delta,motion,gather,space_held,strike,aim,entry_pressed or collect)

func snapshot() -> Dictionary:
	var result := super.snapshot()
	result.population_version = 2
	result.space_version = POND_SPACE_VERSION if region == "pond" else 4
	if landmark_sites: result.landmark_sites = true
	if flower_bay: result.flower_bay = true
	result.field_skills = skills.snapshot()
	result.supply_rank = supply_rank
	result.encounters = guards.map(func(g: Guard): return g.snapshot())
	result.hurt_left = guard_hurt_left
	result.protection = _guard_protection
	return result

func restore(data: Variant, allow_gate_arrival := false) -> bool:
	if not data is Dictionary or data.get("population_version") not in [1,2] or data.get("supply_rank") not in [0,1,2]: return false
	if data.has("flower_bay") and (data.flower_bay != true or data.region != "pond" or not data.get("landmark_sites",false)): return false
	var restored_skills := FieldSkills.new()
	if not restored_skills.restore(data.get("field_skills",{})): return false
	if data.has("landmark_sites") and (not data.landmark_sites is bool or not data.landmark_sites): return false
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
	if not data.get("trip_seed") is int or data.trip_seed<1: return false
	var version = data.get("space_version",1)
	if version not in [1,2,3,4,POND_SPACE_VERSION] or data.get("region") not in Layout.NODE_DATA: return false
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
	var modern: bool = data.population_version==2
	var next_guards: Array[Guard] = []
	if modern:
		if not data.get("encounters") is Array or data.encounters.size()!=Guard.FLOWERS.size() or data.flowers.size()!=36: return false
		if not _valid_protection(data): return false
		var expected = get_script().new()
		expected._configure_trip(data.region,0,data.trip_seed,data.get("landmark_sites",false),data.get("flower_bay",false))
		for i in Guard.FLOWERS.size():
			var g: Guard = expected.guards[i]
			if not g.restore(data.encounters[i]): return false
			if not active_material(i,data.supply_rank) and g.state!="perch": return false
			next_guards.append(g)
	elif data.has("guard"):
		if data.region!="pond" or not data.guard is Dictionary or not _valid_guard(data.guard): return false
	if not super.restore(data,allow_gate_arrival): return false
	skills = restored_skills
	last_action = last_action.replace("蚊翅鳞","蝶粉").replace("银翅粉","蝶粉").replace("小蚊","蝴蝶")
	supply_rank = int(data.supply_rank)
	if modern:
		guards = next_guards
		for guard in guards: guard.flower_clock = elapsed
		guard_hurt_left = data.hurt_left
		_guard_protection = data.protection
	else:
		_migrate_encounters(data.get("guard",{}))
	# Older trips could be saved between the finishing hit and physical pickup.
	for item in materials:
		if item.dropped: take_material(item.id,item.p)
	return true

func _migrate_encounters(old: Dictionary) -> void:
	for g in guards:
		var item := materials[g.slot]
		if g.slot==GUARD_MATERIAL_ID and old.has("version"):
			g.restore(old)
			guard_hurt_left = old.hurt_left
			_guard_protection = old.protection
		elif g.slot==GUARD_MATERIAL_ID and old.get("state","") in ["flee","away","return"]:
			g.hp = 0
			g.state = "away"
		# A detached or collected old plant reward consumes the same guard slot.
		if (item.dropped or item.taken) and g.hp>0:
			g.hp = 0
			g.state = "away"
			g.time = 0
		if not item.dropped:
			var collected: bool = item.taken
			_clear_material(item)
			item.taken = collected
		else:
			item.erase("resin_draw")
			item.hits = 0
			item.stun = 0.0
	last_action = "飞近花丛采蜜，或振翅驱开守花的邻居"

static func _valid_protection(data: Dictionary) -> bool:
	if not _number(data.get("hurt_left")) or data.hurt_left<0 or data.hurt_left>0.35: return false
	return _number(data.get("protection")) and data.protection>=data.hurt_left and data.protection<=1

static func _valid_guard(guard: Dictionary) -> bool:
	var legacy := not guard.has("version")
	var times := OLD_GUARD_TIMES if legacy else Guard.BUTTERFLY
	if not guard.get("state") is String: return false
	if not _number(guard.get("time")) or guard.time < 0: return false
	if times.has(guard.state):
		if guard.time >= times[guard.state]: return false
	elif guard.state not in (["perch"] if legacy else ["perch","away"]) or guard.time != 0: return false
	if not guard.get("flee_from") is Vector2 or not guard.flee_from.is_finite(): return false
	if guard.flee_from.length() > (65.0 if legacy else 270.0): return false
	if not guard.get("flee_side") is int or guard.flee_side not in [-1,1]: return false
	if legacy: return true
	if guard.version != 2 or not guard.get("hp") is int or guard.hp < 0 or guard.hp > 3: return false
	if (guard.hp == 0) != (guard.state in ["flee","away"]): return false
	if not guard.get("owns_site") is bool or not guard.get("contacted") is bool: return false
	if not guard.get("target") is Vector2 or not guard.target.is_finite() or guard.target.distance_to(Vector2(-38,-28))>213.0: return false
	if not _number(guard.get("hurt_left")) or guard.hurt_left < 0 or guard.hurt_left > 0.35: return false
	return _number(guard.get("protection")) and guard.protection >= guard.hurt_left and guard.protection <= 1.0

func _valid_material_position(item: Dictionary, data: Dictionary) -> bool:
	if data.population_version == 2:
		var g: Dictionary = data.encounters[item.id]
		if item.has("resin_draw") or item.get("hits")!=0 or item.get("stun")!=0: return false
		if (item.taken or item.dropped) and (g.hp>0 or not item.enabled): return false
		if not item.dropped:
			return item.phase=="empty" and item.phase_time==0 and item.p==item.anchor and not item.has("drop_origin") and not item.has("drop_end")
		if not item.has("drop_origin"):
			return not item.has("drop_end") and super._valid_material_position(item,data)
		return _valid_drift(item,data.flowers[Guard.FLOWERS[item.id]].p+g.flee_from)
	var guard: Dictionary = data.get("guard",{})
	var assigned: bool = data.region == "pond" and guard.get("version") == 2 and guard.get("owns_site",false) == true and item.id == GUARD_MATERIAL_ID
	if not assigned or not item.dropped:
		if item.has("drop_origin") or item.has("drop_end"): return false
		if assigned and (item.phase != "empty" or item.phase_time != 0.0 or item.p != item.anchor or (guard.hp > 0 and item.taken)): return false
		return super._valid_material_position(item,data)
	if guard.hp!=0: return false
	return _valid_drift(item,data.flowers[GUARD_FLOWER_ID].p+guard.flee_from)

func _valid_drift(item: Dictionary, start: Vector2) -> bool:
	if not item.get("drop_origin") is Vector2 or not item.get("drop_end") is Vector2 or not _number(item.phase_time): return false
	if not item.drop_origin.is_finite() or not item.drop_end.is_finite(): return false
	if not start.is_equal_approx(item.drop_origin) or start.distance_to(item.drop_end)>DROP_DRIFT+.01: return false
	var t := smoothstep(0,DRIFT_SECONDS,float(item.phase_time))
	return Vector2(item.p).is_equal_approx(start.lerp(item.drop_end,t))
