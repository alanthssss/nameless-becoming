extends "res://region_game/forage_field_skills.gd"
## Action-specific field memory. A flower's per-cycle flags clear only when its
## stock actually refills. Marks and hand-off progress cannot pay the same bloom twice.
var flower_flags := {}
var work_id := -1
var working_since := 0.0
var last_direction := Vector2.RIGHT
var last_pick := -1
var last_pick_at := -10.0
var last_pair := []
var last_pair_at := -10.0
var pivot_id := -1
var pivot_until := 0.0
var pivot_extended := false
var leave_id := -1
var color_used := 0
var finish_used := 0
var shade_until := 0.0
var shade_row := -1
var work_light := false
var in_gap := false
var gap_bonus := false
var gap_side := 0
var skim_until := 0.0
var skim_contact := 0.0
var time_outside := {}
var new_press := false
var previous_held := false
var farthest := 0.0
var touched := {}
var heard_id := -1
var habitat_ids: Array[int] = [6,10,15,20,18,8]
const HABITAT_OFFSETS := [Vector2(-138,79),Vector2(-52,63),Vector2(54,18),Vector2(142,33),Vector2(262,63),Vector2(354,87)]

func place_habitats(field) -> void:
	var origin: Vector2 = field.layout.nodes[1].p
	for i in habitat_ids.size():
		field.flowers[habitat_ids[i]].p=origin+HABITAT_OFFSETS[i]
	var obstacles: Array[Rect2]=[]
	for f in field.flowers:
		if f.id in habitat_ids or f.id==field.VIOLET_ENTRY_FLOWER: continue
		for id in habitat_ids:
			if f.p.distance_to(field.flowers[id].p)<112:
				f.p=field._nearby_open_ground(f,field.flowers,field.layout,obstacles,32,field.RETURN_CLEARANCE)
				break

func bed(id: int) -> int:
	var position:=habitat_ids.find(id)
	return 20+floori(position*.5) if position>=0 else floori(id/3.0)

func obstruction(field, id: int) -> Rect2:
	var center: Vector2=field.flowers[id].p-opening(id)*30.0
	return Rect2(center-Vector2(8,29),Vector2(16,58))

func obstructed(field, start: Vector2, finish: Vector2, margin := 0.0) -> bool:
	if field.region not in ["forest","hedge"]: return false
	for id in habitat_ids:
		var r:=obstruction(field,id).grow(margin)
		if not r.grow(start.distance_to(finish)).has_point(start): continue
		if r.has_point(finish): return true
		if r.has_point(start): continue
		var corners:=[r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]
		for edge in 4:
			if Geometry2D.segment_intersects_segment(start,finish,corners[edge],corners[(edge+1)%4])!=null: return true
	return false

func feature(field, id: int) -> String:
	if field.region == "forest" and id in habitat_ids: return "hollow"
	if field.region == "hedge" and id in habitat_ids: return "seam"
	return ""

func opening(id: int) -> Vector2:
	return Vector2.RIGHT if id in [6,15,18] else Vector2.LEFT

func lit(field, id: int) -> bool:
	return field.region == "forest" and fmod(field.elapsed + float(id % 4)*2.5,8.0) < 3.5

func slit_open(field, id: int) -> bool:
	return fmod(field.elapsed+id,4.0)<2.6

func marked_once(id: int, key: String) -> bool:
	return bool(flower_flags.get(id,{}).get(key,false))

func remember(id: int, key: String) -> void:
	if not flower_flags.has(id): flower_flags[id]={}
	flower_flags[id][key]=true

func accepts(field, id: int, second: int) -> bool:
	var f: Dictionary = field.flowers[id]
	if not f.enabled or f.stock<=0 or not field.clear_line(field.p,f.p): return false
	var gap: float = field.p.distance_to(f.p)
	var range_limit: float = field.stats.harvest_radius()
	var zone := feature(field,id)
	var side: Vector2 = f.p.direction_to(field.p)
	if zone == "hollow":
		if tier("gather_hollow")==0 or side.dot(opening(id)) < cos(deg_to_rad(maxf(8,amount("gather_angle")))): return false
		if field.face.dot(-side) < 0.5: return false
		range_limit += amount("gather_deep")
	elif zone == "seam":
		if tier("gather_seam")==0 or side.dot(opening(id)) < .45: return false
		if not slit_open(field,id):
			if float(f.progress)>0:
				if not time_outside.has(id): time_outside[id]=field.elapsed
				if field.elapsed-float(time_outside[id])>amount("gather_lee"): f.progress=0.0
			return false
		time_outside.erase(id)
	if second >= 0:
		var near: Vector2 = field.flowers[second].p
		if near.direction_to(field.p).dot(near.direction_to(f.p))>0: range_limit+=amount("gather_pair_gap")
		if field.region=="forest" and bed(id) == bed(second) and near.distance_to(f.p)<=amount("gather_bough"):
			range_limit=maxf(range_limit,field.p.distance_to(near)+near.distance_to(f.p))
	if id==work_id and gap>range_limit and field.elapsed<=skim_until and skim_contact>0: range_limit+=26.0
	if id==work_id and field.region=="pond" and side.y>0 and amount("gather_rim")>0 and gap>range_limit:
		if not time_outside.has(id): time_outside[id]=field.elapsed
		if field.elapsed-float(time_outside[id])<=amount("gather_rim"): range_limit+=28.0
	elif zone!="seam": time_outside.erase(id)
	return gap<=range_limit

func choose_flower(field, selected: Array[int]) -> int:
	var best := -1
	var weight := INF
	for f in field.flowers:
		if field.harvest_capacity("twin" in field.stats.owned,f.id)<=field.cargo: continue
		if f.id in selected or not accepts(field,f.id,-1 if selected.is_empty() else selected.front()): continue
		var score: float = field.p.distance_to(f.p)
		if new_press and selected.is_empty() and tier("gather_aim"):
			score += absf(field.face.angle_to(field.p.direction_to(f.p)))*320
		if score<weight:
			best=f.id
			weight=score
	return best

func prepare_bloom(field, f: Dictionary, pair: Array[int], dt: float) -> float:
	var id: int = f.id
	var floor_progress := 0.0
	var rate := 1.0
	var pressing := not marked_once(id,"started")
	if pressing:
		remember(id,"started")
		if field.v.length()>40 and field.p.distance_to(f.p)<48 and field.face.dot(last_direction)>.96: floor_progress=maxf(floor_progress,amount("gather_pass")*.01)
		if lit(field,id): floor_progress=maxf(floor_progress,amount("gather_shaft")*.01)
		if field.region=="hedge" and new_press and feature(field,id)=="seam" and not field.guard_blocks(id):
			var guard = field.flower_guard(id)
			if guard!=null and (guard.hp==0 or guard.state=="recover"): floor_progress=maxf(floor_progress,amount("gather_webline")*.01)
		if last_pick>=0 and field.region=="hedge":
			var previous: Vector2 = field.flowers[last_pick].p
			if bed(id)==bed(last_pick) and opening(id)!=opening(last_pick) and field.elapsed-last_pick_at<=amount("gather_hinge"): floor_progress=maxf(floor_progress,.3)
			if absf(previous.x-f.p.x)<=180 and (id%2)!=(last_pick%2): floor_progress=maxf(floor_progress,amount("gather_forkbed")*.01)
		if results.manual==0 and color_of(field,id)==context.get("honey_color",""):
			floor_progress=maxf(floor_progress,amount("gather_bouquet")*.01)
		if pair.size()==2 and last_pair.size()==2 and id not in last_pair and amount("gather_pairbounce")>0 and field.elapsed-last_pair_at<=amount("gather_pairbounce"):
			floor_progress=maxf(floor_progress,.12)
		if id==pivot_id and field.elapsed<=pivot_until: floor_progress=maxf(floor_progress,.65 if tier("pivot")==2 else .45)
		var last := previous_region()
		if last in ["pond","violet"] and last!=field.region and field.region in ["pond","violet"] and int(context.get("last_manual",0))>0 and color_used<amount("gather_duet"):
			remember(id,"duet")
			color_used+=1
		var dist: float=field.p.distance_to(field.layout.nodes[0].p)
		if field.region in ["pond","violet"] and color_of(field,id)==context.get("honey_color","") and farthest>750 and dist<farthest-280 and not touched.has(id) and finish_used<amount("gather_homebloom"):
			remember(id,"homebloom")
			finish_used+=1
		touched[id]=true
		f.progress=maxf(f.progress,floor_progress)
	if marked_once(id,"homebloom"): rate*=1.25
	if marked_once(id,"duet"): rate*=1.2
	if work_id==id:
		if field.v.length()>8 or field.p.distance_to(f.p)>48: working_since=field.elapsed
		if amount("gather_still")>0 and field.elapsed-working_since>=amount("gather_still"): rate*=1.3
		if work_light and not lit(field,id):
			shade_until=field.elapsed+amount("gather_shade")
			shade_row=bed(id)
		work_light=lit(field,id)
		if field.region=="forest" and bed(id)==shade_row and field.elapsed<shade_until: rate*=1.35
		var speed: float=field.v.length()
		if tier("skim")>0 and speed>=10:
			var turn:=absf(rad_to_deg(field.face.angle_to(last_direction)))
			if speed<=(145.0 if tier("skim")==2 else 105.0) or (skim_contact>0 and turn>0.1 and turn<=amount("gather_bend")):
				skim_contact+=dt
				if skim_contact>=(.4 if tier("skim")==2 else .6): skim_until=field.elapsed+(2.5 if tier("skim")==2 else 1.5)
	return rate

func tick_gather(field, held: bool) -> void:
	new_press=held and not previous_held
	previous_held=held
	farthest=maxf(farthest,field.p.distance_to(field.layout.nodes[0].p))
	if not held:
		work_id=-1
		shade_until=0
		skim_contact=0
	if pivot_id>=0 and field.elapsed>pivot_until: pivot_id=-1
	var heard:=-1
	if held and field.region=="forest" and field.v.length()<10 and amount("gather_fern")>0:
		var best:=amount("gather_fern")
		for id in habitat_ids:
			var f: Dictionary=field.flowers[id]
			var distance: float=field.p.distance_to(f.p)
			if not f.enabled or f.stock<=0 or distance>best or field.face.dot(field.p.direction_to(f.p))<.4: continue
			best=distance
			heard=id
	if heard>=0 and heard!=heard_id: field._event("tap",-1)
	heard_id=heard
	var inside:=false
	if field.region=="hedge":
		for id in habitat_ids:
			var f: Dictionary=field.flowers[id]
			if field.p.distance_to(f.p)>60: continue
			inside=true
			var side:=1 if field.p.x>=f.p.x else -1
			if in_gap and gap_side!=side:
				gap_bonus=true
				if pivot_id>=0 and not pivot_extended:
					pivot_until+=amount("gather_loop")
					pivot_extended=true
			gap_side=side
			break
	in_gap=inside
