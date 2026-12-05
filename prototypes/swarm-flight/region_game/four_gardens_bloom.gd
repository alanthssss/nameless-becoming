extends RefCounted
## Flower husbandry changes the actual field clocks. Planted flowers live in
## their own nursery so older trips retain their exact 36 wild flower IDs.
const Catalog = preload("res://region_game/four_gardens_catalog.gd")
const AREAS := ["pond","meadow","forest","hedge"]
const BEDS := ["近岸","弯心","远岸","侧湾"]
const AGE := [0.5,1.0/1.4,1.0]
const OPEN_AGE := 0.45
const REACH := 145.0
var clock := 0.0
var plans := {}
var calendars := {}
var field_seasons := {}
var nursery := {}
var tablebeds := {}
var relay: Array = []
var relay_index := 0
var relay_ready := false
var seed_load := 0
var seed_origin := ""
var sealed_powder := {}
var cistern := 0
var trip := {}
var beds: Array = []
var bed_of := {}
var pending_collect := false
var before_cargo := 0
var levels := {}
var level_key := -1

func _cache(m) -> void:
	var key: int = m.owned.hash()
	if key == level_key: return
	level_key = key
	levels.clear()
	for cell in Catalog.data().cells:
		if cell.branch == "bloom":
			var n: int = m.skill_level(cell.id)
			if n > 0: levels[cell.id] = n

func _level(key: String) -> int:
	return levels.get(key,0)

func _plan(area: String) -> Dictionary:
	if not plans.has(area): plans[area] = {}
	return plans[area]

func _point(m, bed: int) -> Vector2:
	return m.field.layout.nodes[clampi(bed,0,3)+1].p

func _in_range(m, point: Vector2, radius := REACH) -> bool:
	return m.field.p.distance_to(point)<=radius and m.field.clear_line(m.field.p,point)

func _near_bed(m) -> int:
	var selected := 0
	for i in range(1,4):
		if _point(m,i).distance_squared_to(m.field.p)<_point(m,selected).distance_squared_to(m.field.p): selected=i
	return selected

func _index_beds(m) -> void:
	beds = [[],[],[],[]]
	bed_of.clear()
	for f in m.field.flowers:
		if not f.enabled: continue
		var selected := 0
		for i in range(1,4):
			if f.p.distance_squared_to(_point(m,i))<f.p.distance_squared_to(_point(m,selected)): selected=i
		beds[selected].append(int(f.id))
		bed_of[int(f.id)] = selected
	for i in 4:
		var at := _point(m,i)
		beds[i].sort_custom(func(a,b): return m.field.flowers[a].p.distance_squared_to(at)<m.field.flowers[b].p.distance_squared_to(at))

func _local(m, state: String) -> Array:
	var ids := []
	for f in m.field.flowers:
		if not f.enabled or not _in_range(m,f.p,m.field.stats.harvest_radius()): continue
		match state:
			"dry": if not f.has("nectar_wait"): continue
			"closed": if f.phase not in ["empty","bud"]: continue
			"ripe": if f.stock<1: continue
		ids.append(int(f.id))
	ids.sort_custom(func(a,b):return m.field.flowers[a].p.distance_squared_to(m.field.p)<m.field.flowers[b].p.distance_squared_to(m.field.p))
	return ids

func _blank() -> Dictionary:
	return {"area":"","watered":false,"spare":0,"water_bed":-1,"pollen":{},"peg":{},"peg_until":0.0,
		"tended":{},"bud":[],"ripple":[],"wave":[],"wave_at":0.0,"shade":{},"delay":{},
		"holds":{},"visited":[],"tide":[],"tide_ready":0.0,"dew":0,"dew_time":0.0,
		"light":-1,"light_until":0.0,"west_by":0.0,"west_used":false,"crown":{},"bait":-1,"ties":[],
		"released":false,"untie_at":0.0,"step_size":0,"wind_side":-1,"web_phase":-1,"still":0.0,
		"seedlings":[],"flower_time":{},"relay_flowers":[],"wind_phase":-1,
		"flood_phase":-1,"reserve_used":[]}

func depart(m) -> void:
	_cache(m)
	trip = _blank()
	trip.area = m.area
	_index_beds(m)
	var plan := _plan(m.area)
	if _level("bloom_calendar")>0 and field_seasons.has(m.area):
		_resume_season(m,field_seasons[m.area])
	var own: Array = nursery.get(m.area,[]).duplicate(true)
	for plant in own:
		trip.seedlings.append({"bed":int(plant.bed),"wait":int(plant.get("wait",2)),"filled":true,"progress":0.0})
	if not sealed_powder.is_empty() and sealed_powder.origin != m.area:
		sealed_powder.remaining -= 1
		if sealed_powder.remaining < 0: sealed_powder.clear()
	if plan.has("reserve"):
		for id in plan.reserve: trip.holds[str(id)] = 12.0
	if plan.has("stagger") and plan.stagger.get("armed",false):
		var delayed: Dictionary = plan.stagger
		for id in beds[int(delayed.bed)]: trip.delay[str(id)] = float(delayed.seconds)
		plan.erase("stagger")
	for bed in plan.get("hold",[]):
		for id in beds[int(bed)]:
			if m.field.available(m.field.flowers[id]): trip.shade[str(id)] = 10.0
	plan.erase("hold")
	if plan.has("tying"):
		for id in beds[int(plan.tying)]:
			if trip.ties.size() >= _level("bloom_trellis"): break
			if not m.field.available(m.field.flowers[id]): trip.ties.append(id)
		plan.erase("tying")
		trip.step_size = ceili(float(trip.ties.size()) / maxi(1,int(plan.get("steps",1))))
	if plan.has("bait"):
		for id in beds[int(plan.bait)]:
			if m.field.flowers[id].stock>0:
				trip.bait = id
				m.field._enter_phase(m.field.flowers[id],"empty",false)
				break
		plan.erase("bait")

# Advance a documented bed while the bee visits another region. Durations are
# converted to seconds on the same clock as the ordinary field simulation.
func _resume_season(m,saved:Dictionary) -> void:
	var times:Array=[18.0/OPEN_AGE,6.0/OPEN_AGE,6.0/AGE[m.field.supply_rank],4.0/AGE[m.field.supply_rank]]
	var phases:=["ripe","fading","empty","bud"]
	var cycle:float=times[0]+times[1]+times[2]+times[3]
	var elapsed:=maxf(0.0,clock-float(saved.at))
	for item in saved.flowers:
		var f:Dictionary=m.field.flowers[int(item.id)]
		if not f.enabled:continue
		var old:int=phases.find(item.phase)
		var offset:float=float(item.elapsed)/(OPEN_AGE if old<=1 else AGE[m.field.supply_rank])
		for i in old:offset+=float(times[i])
		var resulting:=fmod(offset+elapsed,cycle)
		var phase:=0
		while resulting>=float(times[phase]) and phase<3:
			resulting-=times[phase]
			phase+=1
		f.phase=phases[phase]
		f.phase_duration=m.field.FLOWER_DURATIONS[f.phase]
		f.phase_time=clampf(resulting*(OPEN_AGE if phase<=1 else AGE[m.field.supply_rank]),0,f.phase_duration-.0001)
		f.progress=0.0
		f.erase("nectar_wait")
		f.stock=int(phase<=1)
		if phase<=1 and old<=1 and offset+elapsed<times[0]+times[1] and float(item.wait)>elapsed:
			f.stock=0
			f.nectar_wait=float(item.wait)-elapsed

func _open_in(m,f: Dictionary) -> float:
	if m.field.available(f): return float(f.get("nectar_wait",0.0))
	return (f.phase_duration-f.phase_time+(4.0 if f.phase=="empty" else 0.0)) / AGE[m.field.supply_rank]

func _observe(m,bed: int) -> void:
	if bed not in trip.visited:
		trip.visited.append(bed)
		for region in plans:
			var delayed:Dictionary=plans[region].get("stagger",{})
			if not delayed.is_empty() and delayed.first.area==m.area and int(delayed.first.bed)==bed: delayed.armed=true
	if not calendars.has(m.area): calendars[m.area]={}
	var soon := INF
	for id in beds[bed]:
		soon = minf(soon,_open_in(m,m.field.flowers[id]))
	if not is_inf(soon): calendars[m.area][str(bed)] = {"at":clock,"wait":soon,"rate":AGE[m.field.supply_rank]}

func _shorten(m,id: int,seconds: float) -> bool:
	var f: Dictionary = m.field.flowers[id]
	if not f.enabled or not m.field.available(f) or not f.has("nectar_wait"): return false
	f.nectar_wait -= seconds
	if f.nectar_wait<=0:
		f.erase("nectar_wait")
		f.stock = 1
	return true

func _water(m,ids: Array,quantity: int,seconds: float) -> int:
	var used := 0
	for id in ids:
		if used>=quantity: break
		if _shorten(m,id,seconds): used+=1
	return used

func _forecast(m,limit: float,count: int,ids: Array) -> String:
	var ready := []
	for id in ids:
		var wait := _open_in(m,m.field.flowers[id])
		if wait>0 and wait<=limit: ready.append([int(id),wait])
	ready.sort_custom(func(a,b):return a[1]<b[1])
	var text := PackedStringArray()
	for item in ready.slice(0,count): text.append("%s花 %d · %.1f 秒" % [BEDS[bed_of[item[0]]],int(item[0])+1,item[1]])
	return "窗口中没有新蜜" if text.is_empty() else "　".join(text)

func _mark(m,id: int) -> bool:
	var key := str(id)
	if trip.tended.has(key) or not _shorten(m,id,3.0 if _level("pollen")==1 else 5.0): return false
	trip.tended[key]=true
	if _level("ripple") > 0:
		if trip.ripple.size() >= 3:
			trip.ripple.clear()
			var ids: Array = bed_of.keys()
			ids.sort_custom(func(a,b):return m.field.flowers[a].p.distance_squared_to(m.field.flowers[id].p)<m.field.flowers[b].p.distance_squared_to(m.field.flowers[id].p))
			trip.wave.clear()
			for other in ids:
				if other!=id and m.field.flowers[other].has("nectar_wait"):
					trip.wave.append(other)
					if trip.wave.size()>=2+_level("ripple"): break
			trip.wave_at = clock
		elif id not in trip.ripple: trip.ripple.append(id)
	if relay.size()>=2 and relay_index==0 and relay[0].area==m.area and int(relay[0].bed)==int(bed_of[id]):
		relay_index=1
	return true

func before_step(m,dt: float,move: Vector2,collect := false) -> void:
	_cache(m)
	if levels.size()<=int(levels.has("supply")) or m.field==null: return
	if trip.is_empty(): depart(m)
	if beds.is_empty(): _index_beds(m)
	clock += dt
	trip.still = float(trip.still)+dt if move.length()<.08 and m.field.v.length()<18 else 0.0
	trip.flower_time.clear()
	for f in m.field.flowers:
		if f.enabled: trip.flower_time[str(f.id)] = f.phase
	pending_collect = collect
	before_cargo = m.field.cargo
	if collect and not trip.get("interact_held",false) and _level("pollen")>0:
		var targets := _local(m,"dry")
		var amount := 0
		for flower in targets:
			if amount<_level("pollen") and _mark(m,flower): amount+=1
	trip.interact_held = collect
	var id := _near_bed(m)
	if _in_range(m,_point(m,id),210):
		_observe(m,id)
		if id==1 and trip.tide.size()>=2 and clock>=trip.tide_ready and _level("tide")>0:
			var n := _level("tide")
			if _water(m,beds[1],1+2*n,3+2*n)>0:
				trip.tide.clear()
				trip.tide_ready=clock+14-2*n
	if not trip.wave.is_empty() and clock>=trip.wave_at:
		_shorten(m,int(trip.wave.pop_front()),2+_level("ripple"))
		trip.wave_at=clock+(2.0 if _level("ripple")==1 else 1.6)
	if not trip.pollen.is_empty():
		trip.pollen.life-=dt
		if trip.pollen.life<=0: trip.pollen.clear()
	if not trip.peg.is_empty() and clock>trip.peg_until:
		trip.peg.life -= dt
		if trip.peg.life<=0: trip.peg.clear()
	if m.area=="forest" and _level("bloom_drip")>0:
		trip.dew_time+=dt
		if trip.dew_time>=5:
			trip.dew_time-=5
			trip.dew=mini(_level("bloom_drip"),trip.dew+1)
	if trip.released and not trip.ties.is_empty() and clock>=trip.untie_at:
		trip.ties=trip.ties.slice(maxi(1,int(trip.step_size)))
		trip.untie_at=clock+3
	_weather(m)

func after_step(m,dt: float,_move: Vector2) -> void:
	if trip.is_empty() or m.field==null or levels.size()<=int(levels.has("supply")): return
	_tick_nursery(m,dt,pending_collect and m.field.cargo == before_cargo and m.field.phase=="active" and not m.field.harvest_needs_release)
	for f in m.field.flowers:
		if not f.enabled: continue
		var id := int(f.id)
		var key := str(id)
		var bed := int(bed_of.get(id,0))
		var old: String = trip.flower_time.get(key,f.phase)
		if old!=f.phase:
			if f.phase=="empty":
				trip.relay_flowers.erase(id)
				if trip.crown.get(key)=="early":
					f.phase_time=minf(f.phase_duration-.01,4.0*AGE[m.field.supply_rank])
					trip.crown.erase(key)
				trip.tended.erase(key)
				trip.shade.erase(key)
			if f.phase=="ripe": _on_open(m,id,bed)
		if f.stock>0: trip.tended.erase(key)
		if f.phase in ["empty","bud"]:
			var wet: bool = m.area=="pond" and _level("bloom_dial")>0 and int(trip.flood_phase)%2==1 and bed in [0,1]
			var trampled := false
			if m.area=="forest" and _level("bloom_squirrelstrip")>0:
				var protected:bool=trip.bait>=0 and bed_of.get(int(trip.bait),-1)==bed and beds[bed].find(id)<1+_level("bloom_squirrelstrip")
				if not protected:
					for guard in m.field.guards:
						if guard.state=="sweep" and m.field.materials[guard.slot].enabled and guard.position().distance_to(f.p)<155:
							trampled=true
							break
			if wet or trampled: f.phase_time=maxf(0.0,f.phase_time-AGE[m.field.supply_rank]*dt)
			if float(trip.delay.get(key,0))>0:
				trip.delay[key]-=dt
				f.phase_time=maxf(0.0,f.phase_time-AGE[m.field.supply_rank]*dt)
			elif bed==int(trip.light) and clock<trip.light_until:
				m.field._advance_life(f,dt*AGE[m.field.supply_rank],false)
			if id in trip.ties and f.phase=="bud": f.phase_time=minf(f.phase_time,maxf(0.0,f.phase_duration-AGE[m.field.supply_rank]))
			if id==trip.bait: f.phase_time=0.0
		else:
			var held: float = trip.holds.get(key,0.0)
			if held>0 and f.stock>0:
				if bed in trip.reserve_used or (trip.visited.size()>=2 and _in_range(m,_point(m,bed),95)):
					trip.holds.erase(key)
					if bed not in trip.reserve_used: trip.reserve_used.append(bed)
				else:
					trip.holds[key]=held-dt
					f.phase_time=maxf(0.0,f.phase_time-dt*OPEN_AGE)
			if float(trip.shade.get(key,0))>0:
				trip.shade[key]-=dt
				f.phase_time=maxf(0.0,f.phase_time-dt*OPEN_AGE)
	if trip.light==0 and clock>=trip.light_until:
		trip.west_by=clock+5
		trip.light=-1

func _on_open(m,id:int,bed:int) -> void:
	var key := str(id)
	if trip.crown.get(key)=="late":
		trip.shade[key]=6.0
		trip.crown.erase(key)
	var plan := _plan(m.area)
	if m.area=="forest" and plan.get("fertility",0)>0 and bed==int(plan.get("fertile_bed",-1)) and id==beds[bed][0]:
		plan.fertility-=1
		for i in 2: trip.seedlings.append({"bed":bed,"wait":3+i,"filled":true,"progress":0.0})

func _weather(m) -> void:
	if m.area=="hedge" and _level("bloom_windward")+_level("bloom_lacemarker")>0:
		var phase:=floori(clock/18.0)
		if phase!=trip.wind_phase:
			if trip.wind_phase>=0:
				var side:=phase%2
				var n:=_level("bloom_windward")
				for j in 4:
					for id in beds[j]:
						if j%2==side and not (int(trip.wind_side)==side and int(beds[j].find(id)/maxi(1,ceili(beds[j].size()/3.0)))<n) and m.field.available(m.field.flowers[id]):
							m.field._enter_phase(m.field.flowers[id],"empty",false)
			trip.wind_phase=phase
	if m.area=="pond" and _level("bloom_dial")>0:
		var phase:=floori(clock/12.0)
		if phase!=trip.flood_phase:
			if phase%2==1:
				for b in [0,1]:
					for id in beds[b]:
						if m.field.available(m.field.flowers[id]): m.field._enter_phase(m.field.flowers[id],"empty",false)
			trip.flood_phase=phase

func harvest(m,flower_id:int,assisted:bool) -> void:
	if assisted or trip.is_empty() or not bed_of.has(flower_id): return
	if flower_id in trip.relay_flowers and relay_index>=2 and relay_index==relay.size():
		relay_ready=true
		trip.relay_flowers.clear()
	if int(bed_of[flower_id])==0 and flower_id not in trip.tide: trip.tide.append(flower_id)
	if trip.crown.get(str(flower_id))=="return":
		_shorten(m,flower_id,3)
		trip.crown.erase(str(flower_id))

func _plant_position(m,bed:int,index:int) -> Vector2:
	var offset := Vector2.from_angle((index%7)*TAU/7.0)*minf(84,26+13*(index/7))
	var center := _point(m,bed)
	return center+offset if m.field.Layout.walkable(m.field.layout,center+offset,14) else center

func _tick_nursery(m,dt:float,collect:bool) -> void:
	var target := -1
	var distance := INF
	for i in trip.seedlings.size():
		var plant: Dictionary = trip.seedlings[i]
		if not plant.filled: continue
		plant.wait=maxf(0.0,float(plant.wait)-dt)
		var at := _plant_position(m,int(plant.bed),i)
		if plant.wait<=0 and _in_range(m,at,m.field.stats.harvest_radius()) and at.distance_to(m.field.p)<distance:
			target=i
			distance=at.distance_to(m.field.p)
	if not collect or target<0 or m.field.cargo>=m.field.capacity() or m.field.guard_hurt_left>0: return
	var plant: Dictionary = trip.seedlings[target]
	plant.progress += m.field.stats.harvest_rate()*dt
	if plant.progress<1: return
	plant.progress=0.0
	plant.filled=false
	m.field.cargo+=1
	var at := _plant_position(m,int(plant.bed),target)
	var bed_ids: Array = beds[int(plant.bed)]
	var provenance := int(bed_ids[target%bed_ids.size()]) if not bed_ids.is_empty() else target%36
	m.field._event("nectar_picked",provenance)
	m.field.events[-1].world_target=at
	m.field.events[-1].planted=true

func finish_trip(m,rescued:bool) -> void:
	if trip.is_empty(): return
	var origin: String=trip.area
	if _level("bloom_calendar")>0 and m.field!=null:
		var record:=[]
		for f in m.field.flowers:
			if f.enabled:
				record.append({"id":int(f.id),"phase":str(f.phase),"elapsed":float(f.phase_time),"wait":float(f.get("nectar_wait",0))})
		field_seasons[origin]={"at":clock,"flowers":record}
	if rescued:
		relay_ready=false
		seed_load=0
		seed_origin=""
		sealed_powder.clear()
	elif relay_ready:
		m.earn_garden_proof("bloom_relay")
		relay_ready=false
	if not rescued and trip.has("to_table"):
		tablebeds[origin]=true
	beds.clear()
	bed_of.clear()
	trip.clear()

func _offer(out:Array,skill:String,verb:String,label:String,args:="",detail:="") -> void:
	if _level(skill)==0: return
	var cell:=Catalog.cell(skill)
	if detail.is_empty(): detail=cell.ranks[_level(skill)-1].effect
	out.append({"id":"bloom/"+skill+"/"+verb+("/"+args if not args.is_empty() else ""),"label":label,"detail":detail})

func _clock_text(area:String, bed:int) -> String:
	var row: Dictionary=calendars.get(area,{}).get(str(bed),{})
	if row.is_empty(): return BEDS[bed]+" · 未探过"
	var cycle:float=10.0/row.rate+24.0/OPEN_AGE
	var remaining:float=float(row.wait)-(clock-float(row.at))
	if remaining<=0: remaining=fposmod(remaining,cycle)
	return "%s · %.0f 秒后开，花期 %.0f 秒" % [BEDS[bed],remaining,24.0/OPEN_AGE]

func actions(m) -> Array[Dictionary]:
	_cache(m)
	var out:Array[Dictionary]=[]
	if m.at_home():
		_home_actions(m,out)
		return out
	if trip.is_empty() or m.field==null: return out
	if beds.is_empty(): _index_beds(m)
	var b:=_near_bed(m)
	var at_bed:=_in_range(m,_point(m,b),210)
	var at_entry:bool=m.field.at_entry()
	var ripe:=_local(m,"ripe")
	var dry:=_local(m,"dry")
	var closed:=_local(m,"closed")
	if dry.any(func(id):return not trip.tended.has(str(id))): _offer(out,"pollen","leave","给身边空花留粉")
	if closed.any(func(id):return m.field.flowers[id].phase=="bud" and id not in trip.bud) and trip.bud.size()<_level("bud"): _offer(out,"bud","open","守护身边的花苞")
	if not ripe.is_empty():
		_offer(out,"bloom_reedshade","shade","拉下苇叶，为回程留蜜")
		if sealed_powder.is_empty(): _offer(out,"bloom_carrypollen","take","从身边花冠取粉")
	if not trip.pollen.is_empty() and at_bed and int(trip.pollen.bed)!=b and not closed.is_empty():
		_offer(out,"bloom_carrypollen","deliver","给另一花床授粉")
		if m.area=="forest" and (int(trip.pollen.pattern)==int(closed[0])%2):
			var names:=["早开冠","迟谢冠","回蜜冠"]
			for i in _level("bloom_pollenflip"): _offer(out,"bloom_pollenflip","cross","授粉 · "+names[i],str(i))
	if float(trip.still)>=.5 and at_bed:
		var n:=_level("forecast")
		_offer(out,"forecast","read","听花信",str(b),_forecast(m,6 if n==1 else 10,2 if n==1 else 4,bed_of.keys()))
	if at_bed and b==1 and not trip.watered:
		for side in [0,2]: _offer(out,"bloom_sluice","water","分水至"+BEDS[side],str(side))
	if at_bed and trip.spare>0:
		for side in [0,2]:
			if side!=int(trip.water_bed): _offer(out,"bloom_spill","spill","溢水至"+BEDS[side],str(side))
	if at_entry:
		if not trip.pollen.is_empty() and trip.peg.is_empty():
			_offer(out,"bloom_pollenpeg","store","在渡口搁粉")
			if sealed_powder.is_empty(): _offer(out,"bloom_paperpollen","seal","将花粉封包返巢")
		if trip.pollen.is_empty() and not trip.peg.is_empty(): _offer(out,"bloom_pollenpeg","take","从渡口取粉")
		if not sealed_powder.is_empty() and sealed_powder.origin!=m.area: _offer(out,"bloom_paperpollen","unseal","拆开异地花粉包")
		_field_planning(m,out)
	if m.area=="forest" and at_bed:
		if b in [0,2]:
			_offer(out,"bloom_canopy","light","拉开"+("东" if b==0 else "西")+"窗",str(b))
			if b==2 and trip.west_by>clock and not trip.west_used:
				_offer(out,"bloom_aftersun","extend","西窗接上东窗余光")
		if trip.dew>0: _offer(out,"bloom_drip","water","将 %d 滴露泼向%s" % [trip.dew,BEDS[b]],str(b))
	if m.area=="hedge" and at_bed:
		if int(clock/9.0)!=int(trip.web_phase):
			for side in [0,2]: _offer(out,"bloom_webdew","water","拨网浇"+BEDS[side],str(side))
		if not trip.pollen.is_empty():
			for i in _level("bloom_slot"):
				var other:=(b+i+1)%4
				for id in beds[other]:
					var f:Dictionary=m.field.flowers[id]
					if not m.field.available(f) and int(id)%2==int(trip.pollen.pattern):
						_offer(out,"bloom_slot","send","穿粉口授粉 · 第 %d 格" % (i+1),str(id))
						break
		if not ripe.is_empty(): _offer(out,"bloom_budding","press","将身旁篱花压入空穴",str(b))
		if not trip.ties.is_empty() and b==bed_of.get(int(trip.ties[0]),-1):
			_offer(out,"bloom_trellis","release","解开此排花结")
		if trip.still>=.5:
			_offer(out,"bloom_lacemarker","listen","听篱墙风铃",str(b),_wind_forecast(b))
	if at_bed:
		if seed_load>0 and m.area!=seed_origin: _offer(out,"bloom_seedcross","plant","种入异地苗 · "+BEDS[b],str(b))
		if not _plants_at(m.area,b).is_empty():
			if seed_origin.is_empty() or seed_origin==m.area:
				if seed_load<_level("bloom_seedcross"): _offer(out,"bloom_seedcross","lift","起一株自家苗",str(b))
			if not tablebeds.has(m.area) and not trip.has("to_table") and tablebeds.size()<_level("bloom_tablebed"): _offer(out,"bloom_tablebed","lift","留一株归巢摆席",str(b))
		if relay_index>0 and relay_index<relay.size() and relay[relay_index].area==m.area and int(relay[relay_index].bed)==b:
			_offer(out,"bloom_relay","relay","触碰本站花牌 · "+BEDS[b],str(b))
	if m.area=="forest" and trip.dew>0 and cistern<2*_level("bloom_cistern") and at_bed:
		_offer(out,"bloom_cistern","fill","收露回巢 · 水缸 %d 滴" % cistern)
	if at_entry and cistern>0 and m.area!=str(_plan("hub").get("water_source","")):
		for side in [0,2]: _offer(out,"bloom_cistern","water","用水缸浇入口"+BEDS[side],str(side))
	return out

func _home_actions(m,out:Array) -> void:
	var planned:Dictionary=_plan("hub")
	var watched:Array=planned.get("calendar",[])
	for region in AREAS:
		if region not in m.garden_visited and region!="pond": continue
		var title:String=m.area_title(region)
		var known:Dictionary=calendars.get(region,{})
		for j in known:
			var b:=int(j)
			if _level("bloom_calendar")>0 and not region in watched:
				_offer(out,"bloom_calendar","track","花历选样 · "+title+" "+BEDS[b],region+"/"+j)
			if relay_index==0 and relay.size()<_level("bloom_relay")+1 and not relay.any(func(stop):return stop.area==region):
				_offer(out,"bloom_relay","write","接花信 · 加入"+title+" "+BEDS[b],region+"/"+j)
			var hold:Array=_plan(region).get("hold",[])
			if hold.size()<_level("bloom_holdbloom") and b not in hold: _offer(out,"bloom_holdbloom","reserve","预约回访 · "+title+" "+BEDS[b],region+"/"+j)
			if _level("bloom_stagger")>0:
				var first:Dictionary=planned.get("stagger_first",{})
				if first.is_empty(): _offer(out,"bloom_stagger","first","错峰先访 · "+title+" "+BEDS[b],region+"/"+j)
				elif first.area!=region:
					_offer(out,"bloom_stagger","later","错峰后访 · "+title+" "+BEDS[b],region+"/"+j,"延后 %d 秒" % int(planned.get("delay_choice",1)))
	if not watched.is_empty():
		var facts:=PackedStringArray()
		for region in watched:
			facts.append(m.area_title(region)+" "+_clock_text(region,int(planned.get("calendar_"+region,0))))
		_offer(out,"bloom_calendar","read","读四地花历","","　".join(facts))
		_offer(out,"bloom_calendar","reset","重选花历样床")
	if _level("bloom_stagger")>0 and planned.has("stagger_first"):
		_offer(out,"bloom_stagger","adjust","错峰时长 · %d 秒" % int(planned.get("delay_choice",1)))
	if not relay.is_empty():
		_offer(out,"bloom_relay","reset","重排接花信 · %d / %d 站" % [relay_index,relay.size()])
	for b in 4:
		if "forest" in m.garden_visited and m.garden_materials.acorn>=1: _offer(out,"bloom_hazel","fertilize","用 1 橡果育床 · "+BEDS[b],str(b))
		if "hedge" in m.garden_visited and m.garden_materials.silk>=1: _offer(out,"bloom_trellis","tie","用 1 蛛丝缚苞 · "+BEDS[b],str(b))
	for b in [0,2]:
		if "forest" in m.garden_visited: _offer(out,"bloom_squirrelstrip","bait","留诱饵花 · "+BEDS[b],str(b))
	if _level("bloom_hedgesteps")>0 and _plan("hedge").has("tying"):
		_offer(out,"bloom_hedgesteps","set","下趟依次松结 · %d 段" % (_level("bloom_hedgesteps")+1))
	if _level("bloom_dial")>0: _offer(out,"bloom_dial","read","查看池岸水尺","",_water_forecast())
	for region in tablebeds:
		if m.feast_rung: _offer(out,"bloom_tablebed","return","宴后归苗 · "+m.area_title(region),region)

func _field_planning(m,out:Array) -> void:
	if m.area in ["pond","meadow"]:
		for b in [0,1,2]: _offer(out,"bloom_plot","sow","湾口播种 · "+BEDS[b],str(b))
		for i in _level("bloom_bankrow"):
			_offer(out,"bloom_bankrow","row",["摆成内岸直排","摆成外岸弧排","分作去回双排"][i],str(i))
		for b in [0,2]:
			if not beds[b].is_empty(): _offer(out,"bloom_reserve","mark","标记回程花 · "+BEDS[b],str(b))
	if m.area=="forest":
		for b in [0,2]: _offer(out,"bloom_leafbed","leaves","翻开"+("向阳" if b==0 else "背阴")+"落叶带",str(b))
		for b in trip.visited: _offer(out,"bloom_graffiti","trace","刻下林床 · "+BEDS[b],str(b),_clock_text(m.area,b))
	if m.area=="hedge":
		for b in [0,2]:
			_offer(out,"bloom_lattice","vine","向"+("外" if b==0 else "内")+"线牵藤",str(b))
			if fmod(clock,18.0)<15: _offer(out,"bloom_windward","screen","遮住"+BEDS[b]+"花床",str(b))

func _water_forecast() -> String:
	var ebb:=fposmod(clock,24.0)
	var result:="淹床 %.1f 秒后" % fposmod(12.0-ebb,24.0)
	if _level("bloom_dial")>=2: result+=" · 退水 %.1f 秒后" % (24.0-ebb)
	if _level("bloom_dial")>=3: result+=" · 退水先露近岸与弯心"
	if _level("bloom_dial")>=4: result+=" · 弯心可采窗 %.1f 秒" % maxf(0.0,12.0-ebb)
	return result

func _wind_forecast(bed:int) -> String:
	var next:=18.0-fmod(clock,18.0)
	var window:=2+4*_level("bloom_lacemarker")
	var parity:=(floori(clock/18.0)+1)%2
	if next>window or bed%2!=parity:return "%s未来 %d 秒可安心采花" % [BEDS[bed],window]
	return "%s · %.1f 秒后起风，花位 %s" % [BEDS[bed],next,str(beds[bed])]

func _plants_at(area:String,bed:int) -> Array:
	var result:=[]
	var plants:Array=nursery.get(area,[])
	for i in plants.size():
		if int(plants[i].bed)==bed: result.append(i)
	return result

func _plant(area:String,bed:int,kind:String,limit:int,wait:=2) -> void:
	if not nursery.has(area): nursery[area]=[]
	var group:Array=nursery[area]
	var first:=-1
	var total:=0
	for i in group.size():
		if group[i].kind==kind:
			if first<0: first=i
			total+=1
	if total>=limit:group.remove_at(first)
	group.append({"bed":bed,"kind":kind,"wait":wait})

func _physical_pollination(m,id:int) -> void:
	m.field._enter_phase(m.field.flowers[id],"ripe",false)
	var f:Dictionary=m.field.flowers[id]
	f.stock=0
	f.progress=0
	f.nectar_wait=float(m.field.NECTAR_SECONDS[m.field.supply_rank])
	trip.pollen.clear()

func perform(m,id:String) -> String:
	var selected:Dictionary={}
	for offer in actions(m):
		if offer.id==id: selected=offer;break
	if selected.is_empty():return "请靠近对应的花床，并检查花期、材料与前置。"
	var parts:=id.split("/")
	var skill:=parts[1]
	var verb:=parts[2]
	var n:=_level(skill)
	var arg:=int(parts[3]) if parts.size()>3 and parts[3].is_valid_int() else 0
	var plan:=_plan(m.area)
	var hub:=_plan("hub")
	match skill:
		"forecast","bloom_dial","bloom_lacemarker": return selected.detail
		"pollen":
			var watered:=0
			for f in _local(m,"dry"):
				if watered<n and _mark(m,f): watered+=1
			return "已为 %d 株空花留粉" % watered
		"bud":
			for f in _local(m,"closed"):
				if m.field.flowers[f].phase=="bud" and f not in trip.bud and trip.bud.size()<n:
					var flower:Dictionary=m.field.flowers[f]
					flower.phase_time=lerpf(flower.phase_duration,flower.phase_time,.78 if n==1 else .65)
					trip.bud.append(f)
		"bloom_plot": _plant(m.area,arg,"plot",n)
		"bloom_reedshade":
			for i in _local(m,"ripe"):
				if not trip.shade.has(str(i)):
					trip.shade[str(i)]=3.0*n
					break
		"bloom_sluice":
			trip.watered=true
			trip.water_bed=arg
			trip.spare=n-_water(m,beds[arg],n,3)
		"bloom_spill":
			trip.spare-=_water(m,beds[arg],mini(trip.spare,n),3)
		"bloom_carrypollen":
			if verb=="take":
				var f:int=_local(m,"ripe")[0]
				trip.pollen={"life":2.0+3*n,"bed":bed_of[f],"pattern":f%2}
			else: _physical_pollination(m,int(_local(m,"closed")[0]))
		"bloom_pollenflip":
			var f:int=_local(m,"closed")[0]
			_physical_pollination(m,f)
			trip.crown[str(f)]=["early","late","return"][arg]
		"bloom_slot": _physical_pollination(m,arg)
		"bloom_reserve":
			if not plan.has("reserve"):plan.reserve=[]
			for i in beds[arg]:
				if i not in plan.reserve:
					if plan.reserve.size()>=n:plan.reserve.pop_front()
					plan.reserve.append(i)
					break
		"bloom_bankrow":
			var list:Array=nursery.get(m.area,[])
			for i in list.size():
				if list[i].kind=="plot":list[i].bed=[0,2,(i%2)*2][arg]
		"bloom_pollenpeg":
			if verb=="store":
				trip.peg=trip.pollen.duplicate()
				trip.pollen.clear()
				trip.peg_until=clock+5*n
			else:
				trip.pollen=trip.peg.duplicate()
				trip.peg.clear()
		"bloom_leafbed","bloom_lattice":
			var list:Array=nursery.get(m.area,[])
			nursery[m.area]=list.filter(func(f):return f.kind!=skill)
			var count:=n if skill=="bloom_leafbed" else n+1
			for i in count:_plant(m.area,arg,skill,count,2 if arg==0 else 6)
		"bloom_canopy","bloom_aftersun":
			if skill=="bloom_aftersun":
				trip.west_used=true
				arg=2
			trip.light=arg
			trip.light_until=clock+1+2*_level("bloom_canopy")+(2*n if skill=="bloom_aftersun" else 0)
		"bloom_hazel":
			m.garden_materials.acorn-=1
			_plan("forest").fertility=n
			_plan("forest").fertile_bed=arg
		"bloom_drip": trip.dew-=_water(m,beds[arg],trip.dew,3)
		"bloom_graffiti":
			var marks:Array=plan.get("inscriptions",[])
			if arg not in marks:
				if marks.size()>=n:marks.pop_front()
				marks.append(arg)
				plan.inscriptions=marks
			return _clock_text(m.area,arg)
		"bloom_squirrelstrip": _plan("forest").bait=arg
		"bloom_webdew":
			trip.web_phase=int(clock/9.0)
			_water(m,beds[arg],n+1,4)
		"bloom_trellis":
			if verb=="tie":
				m.garden_materials.silk-=1
				_plan("hedge").tying=arg
			else:
				var length:int=trip.step_size if int(_plan("hedge").get("steps",1))>1 else trip.ties.size()
				trip.ties=trip.ties.slice(maxi(1,length))
				trip.released=true
				trip.untie_at=clock+3
		"bloom_budding":
			var f:int=_local(m,"ripe")[0]
			m.field._enter_phase(m.field.flowers[f],"empty",false)
			_plant(m.area,arg,"layer",n)
		"bloom_windward":trip.wind_side=int(arg/2)
		"bloom_hedgesteps":_plan("hedge").steps=n+1
		"bloom_calendar":
			if verb=="read":return selected.detail
			if verb=="reset":hub.calendar=[]
			else:
				var set:Array=hub.get("calendar",[])
				if set.size()>=n:set.pop_front()
				set.append(parts[3])
				hub.calendar=set
				hub["calendar_"+parts[3]]=int(parts[4])
		"bloom_seedcross","bloom_tablebed":
			if verb=="return":
				_plant(parts[3],0,"returned",4)
				tablebeds.erase(parts[3])
			elif verb=="plant":
				_plant(m.area,arg,"transplant",n)
				seed_load-=1
				if seed_load==0:seed_origin=""
			else:
				var i:int=_plants_at(m.area,arg)[0]
				nursery[m.area].remove_at(i)
				for plant in trip.seedlings:
					if int(plant.bed)==arg and plant.filled:
						plant.filled=false
						break
				if skill=="bloom_seedcross":
					seed_origin=m.area
					seed_load+=1
				else:trip.to_table=true
		"bloom_paperpollen":
			if verb=="seal":
				sealed_powder={"origin":m.area,"remaining":n,"pollen":trip.pollen.duplicate()}
				trip.pollen.clear()
			else:
				trip.pollen=sealed_powder.pollen.duplicate()
				trip.pollen.bed=-1
				sealed_powder.clear()
		"bloom_stagger":
			if verb=="adjust":hub.delay_choice=int(hub.get("delay_choice",1))%(4*n)+1
			elif verb=="first":hub.stagger_first={"area":parts[3],"bed":int(parts[4])}
			else:
				_plan(parts[3]).stagger={"first":hub.stagger_first.duplicate(),"bed":int(parts[4]),"seconds":int(hub.get("delay_choice",1))}
				hub.erase("stagger_first")
		"bloom_cistern":
			if verb=="fill":
				var drops:=mini(2*n-cistern,trip.dew)
				trip.dew-=drops
				cistern+=drops
				hub.water_source=m.area
			else:cistern-=_water(m,beds[arg],cistern,3)
		"bloom_holdbloom":
			var target:=_plan(parts[3])
			if not target.has("hold"):target.hold=[]
			target.hold.append(int(parts[4]))
		"bloom_relay":
			if verb=="reset":
				relay.clear()
				relay_index=0
				relay_ready=false
			elif verb=="write":relay.append({"area":parts[3],"bed":int(parts[4])})
			else:
				var treated:=[]
				for f in beds[arg]:
					if treated.size()<2 and _shorten(m,int(f),4):treated.append(f)
				if treated.is_empty():return "这张床目前没有需要补蜜的空花。"
				relay_index+=1
				if relay_index==relay.size():trip.relay_flowers=treated
	return selected.label+" · 已完成"

func markers(m) -> Array[Dictionary]:
	_cache(m)
	var out:Array[Dictionary]=[]
	if m.at_home():
		for region in tablebeds:
			out.append({"p":m.HUB_BELL+Vector2(32*(AREAS.find(region)+1),-15),"label":m.area_title(region)+"席花"})
		return out
	if trip.is_empty() or m.field==null or levels.size()<=int(levels.has("supply")):return out
	for b in 4:out.append({"p":_point(m,b),"label":BEDS[b]+"花床"})
	for i in trip.seedlings.size():
		var plant:Dictionary=trip.seedlings[i]
		if plant.filled:
			out.append({"p":_plant_position(m,int(plant.bed),i),"label":"育苗花 · 可采" if plant.wait<=0 else "育苗花苞","flower":true})
	for j in _plan(m.area).get("inscriptions",[]):
		out.append({"p":m.field.layout.nodes[0].p+Vector2(0,22*(_plan(m.area).inscriptions.find(j)+1)),"label":_clock_text(m.area,j)})
	if relay_index<relay.size() and relay[relay_index].area==m.area:
		out.append({"p":_point(m,int(relay[relay_index].bed))+Vector2(0,-25),"label":"接花信 · 本站"})
	return out

func snapshot() -> Dictionary:
	return {"clock":clock,"plans":plans,"calendars":calendars,"field_seasons":field_seasons,"nursery":nursery,"tablebeds":tablebeds,
		"relay":relay,"relay_index":relay_index,"relay_ready":relay_ready,"seed_load":seed_load,"seed_origin":seed_origin,
		"sealed_powder":sealed_powder,"cistern":cistern,"trip":trip}.duplicate(true)

static func _number(value:Variant,low:float,high:float) -> bool:
	return typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(value) and value>=low and value<=high

static func _whole(value:Variant,low:int,high:int) -> bool:
	return _number(value,low,high) and float(value)==floorf(value)

static func _bed(value:Variant) -> bool:
	return _whole(value,0,3)

static func _station(item:Variant) -> bool:
	return item is Dictionary and item.get("area","") in AREAS and _bed(item.get("bed"))

static func _ids(value:Variant,max_id:int,limit:int) -> bool:
	if not value is Array or value.size()>limit: return false
	var seen:={}
	for id in value:
		if not _whole(id,0,max_id) or seen.has(id):return false
		seen[id]=true
	return true

static func _powder(item:Variant) -> bool:
	return item is Dictionary and (item.is_empty() or (_number(item.get("life"),0,14.01) and _whole(item.get("bed"),-1,3) and _whole(item.get("pattern"),0,1)))

func _valid_plans(saved:Dictionary) -> bool:
	for region in saved:
		if region not in AREAS and region!="hub":return false
		var plan:Variant=saved[region]
		if not plan is Dictionary:return false
		for key in plan:
			var item:Variant=plan[key]
			match key:
				"reserve": if not _ids(item,35,3):return false
				"hold","inscriptions": if not _ids(item,3,3):return false
				"fertile_bed","tying","bait": if not _bed(item):return false
				"fertility": if not _whole(item,0,3):return false
				"steps": if not _whole(item,1,4):return false
				"stagger_first": if not _station(item):return false
				"delay_choice": if not _whole(item,1,16):return false
				"water_source": if item not in AREAS:return false
				"calendar":
					if not item is Array or item.size()>4:return false
					for area in item:
						if area not in AREAS:return false
				"stagger":
					if not item is Dictionary or not _station(item.get("first")) or not _bed(item.get("bed")) or not _whole(item.get("seconds"),1,16) or not item.get("armed",false) is bool:return false
				_:
					if not key is String or not key.begins_with("calendar_") or key.trim_prefix("calendar_") not in AREAS or not _bed(item):return false
	return true

func _valid_fields(data:Dictionary) -> bool:
	for region in data.calendars:
		var rows:Variant=data.calendars[region]
		if region not in AREAS or not rows is Dictionary or rows.size()>4:return false
		for bed in rows:
			var item:Variant=rows[bed]
			if str(bed) not in ["0","1","2","3"] or not item is Dictionary:return false
			if not _number(item.get("at"),0,1e12) or not _number(item.get("wait"),0,200) or not _number(item.get("rate"),.49,1.01):return false
	for region in data.field_seasons:
		var sample:Variant=data.field_seasons[region]
		if region not in AREAS or not sample is Dictionary or not _number(sample.get("at"),0,1e12):return false
		if not sample.get("flowers") is Array or sample.flowers.size()>36:return false
		for f in sample.flowers:
			if not f is Dictionary or not _whole(f.get("id"),0,35) or f.get("phase","") not in ["ripe","fading","empty","bud"]:return false
			if not _number(f.get("elapsed"),0,18) or not _number(f.get("wait"),0,20):return false
	for region in data.nursery:
		if region not in AREAS or not data.nursery[region] is Array or data.nursery[region].size()>40:return false
		for plant in data.nursery[region]:
			if not plant is Dictionary or not _bed(plant.get("bed")) or not _whole(plant.get("wait"),0,10) or plant.get("kind","") not in ["plot","bloom_leafbed","bloom_lattice","layer","transplant","returned"]:return false
	for region in data.tablebeds:
		if region not in AREAS or data.tablebeds[region]!=true:return false
	return true

func _valid_trip(saved:Dictionary) -> bool:
	if saved.is_empty():return true
	var layout:=_blank()
	for key in layout:
		if not saved.has(key):return false
		var v:Variant=saved[key]
		match typeof(layout[key]):
			TYPE_DICTIONARY: if not v is Dictionary or v.size()>36:return false
			TYPE_ARRAY: if not v is Array or v.size()>90:return false
			TYPE_FLOAT,TYPE_INT: if not _number(v,-1,1e12):return false
			TYPE_BOOL: if not v is bool:return false
	if saved.area not in AREAS or not _powder(saved.pollen) or not _powder(saved.peg):return false
	for key in ["bud","ripple","relay_flowers","wave","tide","ties"]:
		if not _ids(saved[key],35,36):return false
	for key in ["visited","reserve_used"]:
		if not _ids(saved[key],3,4):return false
	for key in ["water_bed","light","wind_side"]:
		if not _whole(saved[key],-1,3):return false
	if not _whole(saved.bait,-1,35) or not _whole(saved.dew,0,4):return false
	for key in ["shade","delay","holds","crown","tended","flower_time"]:
		for id in saved[key]:
			if not id is String or not id.is_valid_int() or not _whole(int(id),0,35):return false
			var item:Variant=saved[key][id]
			match key:
				"crown": if item not in ["early","late","return"]:return false
				"flower_time": if item not in ["ripe","fading","empty","bud"]:return false
				"tended": if item!=true:return false
				_: if not _number(item,-.1,20):return false
	for plant in saved.seedlings:
		if not plant is Dictionary or not _bed(plant.get("bed")) or not plant.get("filled") is bool:return false
		if not _number(plant.get("wait"),0,10) or not _number(plant.get("progress"),0,1):return false
	return true

func restore(data:Variant) -> bool:
	if not data is Dictionary:return false
	if data.is_empty():return true
	if not _number(data.get("clock"),0,1e12):return false
	for key in ["plans","calendars","field_seasons","nursery","tablebeds","sealed_powder","trip"]:
		if not data.get(key) is Dictionary:return false
	if not _whole(data.get("seed_load"),0,3) or not _whole(data.get("cistern"),0,8):return false
	if not data.get("relay") is Array or data.relay.size()>4 or not _whole(data.get("relay_index"),0,data.relay.size()):return false
	if data.get("seed_origin")!="" and data.seed_origin not in AREAS:return false
	if not data.get("relay_ready") is bool:return false
	var seen:={}
	for stop in data.relay:
		if not _station(stop) or seen.has(stop.area):return false
		seen[stop.area]=true
	var packet:Dictionary=data.sealed_powder
	if not packet.is_empty() and (packet.get("origin","") not in AREAS or not _whole(packet.get("remaining"),0,3) or not _powder(packet.get("pollen"))):return false
	if not _valid_plans(data.plans) or not _valid_fields(data) or not _valid_trip(data.trip):return false
	for key in snapshot():
		set(key,data[key].duplicate(true) if data[key] is Dictionary or data[key] is Array else data[key])
	beds.clear()
	bed_of.clear()
	level_key=-1
	return true
