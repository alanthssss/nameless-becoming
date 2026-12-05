extends "res://region_game/gather_field_skills.gd"
## Short-lived field state is saved alongside the flower stock it refers to.
const FORK_SECONDS := 0.35
const BAY_FLOWERS := [6,10,15,20,18,8,28,26,32]
const BAY_OFFSETS := [Vector2(-72,67),Vector2(26,93),Vector2(117,52),Vector2(180,-29),Vector2(322,42),Vector2(405,101),Vector2(247,-12),Vector2(385,-30),Vector2(-348,64)]
var mark := -1
var mark_from := -1
var mark_until := 0.0
var manual: Array[int] = []
var streak: Array[int] = []
var last_manual := -10.0
var held_chain := true
var cascade_ready := 0.0
var note := ""
var note_until := 0.0
var garland_from := -1
var garland_to := -1
var garland_until := 0.0

func place_bay(field) -> void:
	var origin: Vector2 = field.layout.nodes[1].p
	for i in BAY_FLOWERS.size(): field.flowers[BAY_FLOWERS[i]].p = origin + BAY_OFFSETS[i]
	var fixed: Array = BAY_FLOWERS + field.JAR_FLOWERS
	var obstacles = field._pond_obstacles(field.layout)
	for flower in field.flowers:
		if flower.id in fixed: continue
		for id in BAY_FLOWERS:
			if flower.p.distance_to(field.flowers[id].p) < 112.0:
				flower.p = field._nearby_open_ground(flower,field.flowers,field.layout,obstacles,32,field.RETURN_CLEARANCE)
				break

func feedback(field, words: String) -> void:
	note = words
	note_until = field.elapsed + 1.15
	field.last_action=words

func tick(field, held: bool) -> void:
	read_ranks(field)
	tick_gather(field,held)
	tick_forage(field)
	if not held and not streak.is_empty(): held_chain = false
	if field.elapsed >= mark_until: mark = -1
	var interval := 5.0 if "garland2" in field.stats.owned else 4.0
	if gap_bonus: interval+=amount("gather_reedgap")
	if field.elapsed - last_manual > interval:
		streak.clear()
		gap_bonus=false

func start_progress(field, working: Array[int]) -> void:
	if mark >= 0 and mark in working and field.elapsed < mark_until:
		var flower: Dictionary = field.flowers[mark]
		var floor_progress := 0.4 if "petal_trace2" in field.stats.owned else 0.25
		flower.progress = maxf(flower.progress,floor_progress)
		remember(mark,"traced")
		mark = -1

func available_slots(field,twin: bool, flower_id := -1) -> int:
	return field.harvest_capacity(twin,flower_id)-field.cargo

func uses_gather(field) -> bool:
	return _tiers.size()>int(tier("gather")>0)+int(tier("twin")>0)+int(tier("beat")>0)+int(tier("reach")>0) or field.region in ["forest","hedge"] or field.capacity_bonus>0 or field.special_allowance.is_valid()

func nearest(field, from_id: int, radius: float, forward_degrees := 180.0, trace := false) -> int:
	var origin: Vector2 = field.flowers[from_id].p
	var best := -1
	var best_score := INF
	for f in field.flowers:
		if not f.enabled or f.stock<=0 or field.guard_blocks(f.id): continue
		if not trace and f.id==leave_id: continue
		if trace and marked_once(f.id,"traced"): continue
		var gap:=origin.distance_to(f.p)
		var reach:=radius
		var angle:=absf(rad_to_deg(field.face.angle_to(origin.direction_to(f.p))))
		var aperture:=forward_degrees
		if not trace and field.region=="forest" and bed(f.id)!=bed(from_id) and forward_degrees>=180: reach+=amount("gather_across")
		if forward_degrees<180 and origin.direction_to(field.layout.nodes[0].p).dot(origin.direction_to(f.p))>.8: aperture+=amount("gather_backline")
		if gap>reach or angle>aperture or not field.clear_line(origin,f.p): continue
		if not trace and available_slots(field,false,f.id)<=0: continue
		var score:=gap
		if not trace and forward_degrees==180.0 and amount("gather_sidepick")>0 and angle<=amount("gather_sidepick"): score=angle*.01-100
		if score<best_score:
			best_score=score
			best=f.id
	return best

func relay(field, from_id: int, to_id: int) -> bool:
	if to_id < 0 or available_slots(field,false,to_id) <= 0: return false
	field.empty_harvested_flower(field.flowers[to_id])
	field.cargo += 1
	field._event("nectar_picked",to_id)
	field.events[-1].twin=false
	field.events[-1].source="relay"
	garland_from = from_id
	garland_to = to_id
	garland_until = field.elapsed+.65
	return true

func after_manual(field) -> void:
	if manual.size()==2:
		last_pair=manual.duplicate()
		last_pair_at=field.elapsed
		if last_pair not in results.pairs: results.pairs.append(last_pair.duplicate())
	elif manual.size()==1 and field._locked.size()==2:
		for other in field._locked:
			if other!=manual[0] and field.flowers[other].stock>0 and not marked_once(other,"handoff"):
				var bloom: Dictionary=field.flowers[other]
				bloom.progress=minf(.9999,bloom.progress+amount("gather_hand_off")*.01)
				remember(other,"handoff")
	for id in manual:
		results.manual+=1
		var previous_pick:=last_pick
		last_pick=id
		last_pick_at=field.elapsed
		if "garland1" in field.stats.owned:
			if streak.is_empty(): held_chain = true
			if id not in streak: streak.append(id)
			last_manual = field.elapsed
			if streak.size() == 3:
				var count := 2 if "garland2" in field.stats.owned else 1
				var tail: int = id
				for i in count:
					var next := nearest(field,id,145.0 if count == 2 else 115.0)
					if not relay(field,id,next): break
					tail = next
				if tail != id:
					feedback(field,"串花")
					if held_chain and "cascade1" in field.stats.owned and field.elapsed >= cascade_ready:
						var strong: bool = "cascade2" in field.stats.owned
						for hop in (3 if strong else 2):
							var reach: float=(150.0 if strong else 120.0)+(amount("gather_banked") if hop==1 and absf(field.face.angle_to(field.flowers[id].p.direction_to(field.flowers[tail].p)))>.12 else 0.0)
							var next := nearest(field,tail,reach,55)
							if not relay(field,tail,next): break
							if tier("gather_backline") and field.region=="pond" and previous_pick>=0:
								var home: Vector2=field.layout.nodes[0].p
								var to_home: Vector2=field.flowers[id].p.direction_to(home)
								var leg: Vector2=field.flowers[tail].p.direction_to(field.flowers[next].p)
								if to_home.dot(field.flowers[streak[0]].p.direction_to(field.flowers[id].p))>.3 and to_home.dot(field.face)>.5 and leg.dot(to_home)>.5 and absf(field.flowers[previous_pick].p.direction_to(field.flowers[id].p).angle_to(leg))>.15:
									proof(field,"gather_backline")
							tail = next
							cascade_ready = field.elapsed + (8 if strong else 10)
							feedback(field,"落英花瀑")
				streak.clear()
				gap_bonus=false
				leave_id=-1
		if "petal_trace1" in field.stats.owned:
			mark = nearest(field,id,150.0 if "petal_trace2" in field.stats.owned else 110.0,180.0,true)
			mark_from = id
			mark_until = field.elapsed+4.0

func action(field, id: String) -> bool:
	read_ranks(field)
	if tier(id)==0: return false
	match id:
		"pivot":
			if last_pick<0 or field.elapsed-last_pick_at>2.0 or field.cargo<=0: return false
			pivot_id=last_pick
			pivot_until=field.elapsed+(24 if tier(id)==2 else 15)
			pivot_extended=false
			feedback(field,"回头花印")
		"gather_endpick":
			var best:=INF
			leave_id=-1
			for f in field.flowers:
				var gap: float=field.p.distance_to(f.p)
				if f.enabled and f.stock>0 and gap<=amount(id) and gap<best and field.face.dot(field.p.direction_to(f.p))>.6 and field.clear_line(field.p,f.p):
					leave_id=f.id
					best=gap
			if leave_id<0: return false
			feedback(field,"此花留给返程")
		"forage_feint","forage_silk":
			if not forage_action(field,id): return false
			feedback(field,"佯动引扑" if id=="forage_feint" else "拨丝引蛛")
		_: return false
	return true

func snapshot() -> Dictionary:
	return {"state":action_snapshot(),"mark":mark,"mark_from":mark_from,"mark_until":mark_until,"streak":streak.duplicate(),
		"last_manual":last_manual,"held_chain":held_chain,"cascade_ready":cascade_ready}

func restore(data: Variant) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	for key in ["mark","mark_from"]:
		var id: Variant = data.get(key)
		if not id is int or id < -1 or id >= 36: return false
	for key in ["mark_until","last_manual","cascade_ready"]:
		var at: Variant = data.get(key)
		if not (at is float or at is int) or not is_finite(float(at)): return false
	if not data.get("streak") is Array or data.streak.size() > 2 or not data.get("held_chain") is bool: return false
	for id in data.streak:
		if not id is int or id < 0 or id >= 36 or id in streak: return false
		streak.append(id)
	if not restore_actions(data.get("state",{})): return false
	mark = data.mark
	mark_from = data.mark_from
	mark_until = data.mark_until
	last_manual = data.last_manual
	held_chain = data.held_chain and streak.is_empty()
	cascade_ready = data.cascade_ready
	return true

const SAVED_ACTIONS := ["flower_flags","work_id","working_since","last_direction","last_pick","last_pick_at",
	"last_pair","last_pair_at","pivot_id","pivot_until","pivot_extended","leave_id","color_used","finish_used",
	"shade_until","shade_row","work_light","gap_bonus","gap_side","skim_until","skim_contact","time_outside","farthest",
	"pursuit","pursuit_until","pursuit_started","pursuit_source","focus_extended","seam_prizes","fruit_prizes",
	"silk_prize","saving_used","firstmark_used","guard_history","known_attacks","new_enemy_hints","results","context","touched","pursuit_origin","pursuit_dir"]

func action_snapshot() -> Dictionary:
	var state:={}
	for key in SAVED_ACTIONS:
		if key=="context": continue
		state[key]=get(key)
	var field_context:={}
	for key in ["honey_color","guard_kind","marked_pairs","last_region","last_manual","last_defeated","last_counter"]:
		if context.has(key): field_context[key]=context[key]
	state.context=field_context
	return state.duplicate(true)

func restore_actions(state: Variant) -> bool:
	if not state is Dictionary or state.size()>SAVED_ACTIONS.size(): return false
	for key in state:
		if key not in SAVED_ACTIONS: return false
		var value: Variant=state[key]
		var sample: Variant=get(key)
		if typeof(value)!=typeof(sample): return false
		if value is float and not is_finite(value): return false
		if value is Vector2 and not value.is_finite(): return false
		if key in ["work_id","last_pick","pivot_id","leave_id"] and (value< -1 or value>=36): return false
		if key in ["pursuit","pursuit_source"] and (value< -1 or value>=6): return false
		if key in ["guard_history","flower_flags","time_outside"]:
			for id in value:
				if not id is int or id<0 or id>=(6 if key=="guard_history" else 36): return false
				if key=="time_outside":
					if not value[id] is float or not is_finite(value[id]): return false
				elif not value[id] is Dictionary: return false
		if key=="context":
			for id in value:
				match id:
					"last_region":
						if value[id] not in ["pond","meadow","forest","hedge"]: return false
					"honey_color":
						if value[id] not in ["blue","rose"]: return false
					"guard_kind":
						if value[id] not in ["butterfly","bird","squirrel","spider"]: return false
					"last_manual","last_defeated":
						if typeof(value[id]) not in [TYPE_INT,TYPE_FLOAT] or value[id]<0 or value[id]>1000000000: return false
					"last_counter":
						if not value[id] is bool: return false
					"marked_pairs":
						if not value[id] is Array or value[id].size()>4: return false
						for pair in value[id]:
							if not pair is Array or pair.size()!=2: return false
							for flower_id in pair:
								if typeof(flower_id) not in [TYPE_INT,TYPE_FLOAT] or flower_id<0 or flower_id>=36: return false
					_: return false
		if key=="results" and (not value.get("pairs") is Array or not value.get("manual") is int or not value.get("defeated") is int or not value.get("counter") is bool): return false
	for key in state: set(key,state[key])
	return true
