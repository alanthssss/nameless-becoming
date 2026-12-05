extends RefCounted

const Bloom = preload("res://region_game/four_gardens_bloom.gd")
const Catalog = preload("res://region_game/four_gardens_catalog.gd")
const Land = preload("res://region_greybox/layout.gd")
const NODES := {"entry":0,"near":1,"fork":2,"far":3,"side":4}
const TITLES := {"entry":"起飞叶","near":"近湾桩","fork":"分风标","far":"远端风标","side":"支路露台",
	"ring_a":"芦环一 →","ring_b":"芦环二 →","leaf_a":"归途叶一","leaf_b":"归途叶二"}
var bloom := Bloom.new()
var trip := {}
var memory := {"routes":{},"signs":{},"reserve":false,"selected":[],"selected_area":"","known":{},"paths":{},"sign_dates":{}}
var levels := {}
var points := {}
var last_speed := 0.0
var previous := Vector2.ZERO
var previous_velocity := Vector2.ZERO
var before_collision := 0.0
var motion_input := Vector2.ZERO
var active := false

static func site(model, id: String) -> Vector2:
	var nodes: Array = model.field.layout.nodes
	if id in NODES: return nodes[NODES[id]].p
	var near: Vector2 = nodes[1].p
	var fork: Vector2 = nodes[2].p
	match id:
		"ring_a": return near.lerp(fork,.25)
		"ring_b": return near.lerp(fork,.54)
		"leaf_a": return near + Vector2(-58,63)
		"leaf_b": return fork + Vector2(65,-68)
	return nodes[0].p

func _rebuild(m) -> void:
	levels.clear()
	for c: Dictionary in Catalog.data().cells:
		if c.branch == "flight": levels[c.id] = m.skill_level(c.id)
	active = levels.values().any(func(n): return n > 0) and m.completed
	points.clear()
	for id in TITLES: points[id] = site(m,id)

const WIND_POSTS := ["near","fork","side"]
const AREAS := ["pond","meadow","forest","hedge"]

func depart(m) -> void:
	_rebuild(m)
	trip = {"used":[],"visited":[],"inside":[],"turns":{},"stopped":0.0,"rest_at":"","rests":0,
		"ring_at":-100.0,"bonus_until":0.0,"speed":1.0,"drain":1.0,"bonus_dir":0.0,"angle":180.0,
		"home_marks":0,"proof_marks":0,"returning":false,"proof":false,"reserved":0.0,"dew":0.0,
		"leaf_id":"","seen_far":false,"gust_end":-100.0,"shelter_end":0.0,"fork_time":-100.0,
		"veer_end":0.0,"thread_end":0.0,"route":[],"bend_chain":[],"branch_chain":[],"track":0.0,
		"last_mark":"","actual_route":[],"old_edge":"","cut_index":-1,"brake":false,"last_burst":false,
		"trail":[[m.field.p.x,m.field.p.y]],"trail_length":0.0,"boost_site":"","last_gust":"","departed_far":false,
		"leaf_departed":false,"leaf_distance":0.0,"furthest":0.0,"honey_left_far":false,"last_leaf":"","last_rest_length":0.0,"nav_target":"","canopy_bank":{},"step_length":0.0}
	if memory.get("selected_area","")==m.area and lv("flight_ringreturn"):
		trip.route=memory.selected.duplicate()
		memory.selected=[]
		memory.selected_area=""
	if m.completed and memory.reserve and lv("flight_sparebeat") and is_equal_approx(m.field.energy,m.field.max_energy()):
		trip.reserved = clampf(m.field.energy-1,0,param("flight_sparebeat"))
		m.field.energy -= trip.reserved
	bloom.depart(m)

func lv(id: String) -> int: return int(levels.get(id,0))

static var _values := {}
static func numbers(id: String, level: int) -> Array:
	if level <= 0: return []
	var key := "%s/%s" % [id,level]
	if not _values.has(key):
		var regex := RegEx.new()
		regex.compile("[0-9]+(?:\\.[0-9]+)?")
		var values := []
		for hit in regex.search_all(Catalog.cell(id).ranks[level-1].effect): values.append(float(hit.get_string()))
		_values[key] = values
	return _values[key]

func param(id: String, index := 0) -> float:
	var values := numbers(id,lv(id))
	return values[index] if index < values.size() else 0.0

func use_once(key: String) -> bool:
	if key in trip.used: return false
	trip.used.append(key)
	return true

func _boost(f,seconds: float,speed: float,drain: float,dir: Vector2,angle: float) -> void:
	trip.boost_site=""
	trip.bonus_until = f.elapsed+seconds
	trip.speed = speed
	trip.drain = drain
	trip.bonus_dir = dir.angle()
	trip.angle = angle

func returning(f) -> bool:
	return trip.seen_far and f.face.dot(f.p.direction_to(points.entry)) > .2

func _change_energy(f,amount: float) -> void:
	f.energy = clampf(f.energy+amount,0,f.max_energy()-float(trip.reserved))

func _wind(f, next := false) -> Vector2:
	var phase:=int(f.elapsed/6.0)+(1 if next else 0)+(1 if f.region in ["violet","hedge"] else 0)
	return Vector2.RIGHT.rotated(.52 if phase%2 == 0 else -.52)

func _shift(f, displacement: Vector2) -> void:
	# Test the bee's full swept path. Wind, branches and lateral slides cannot
	# jump the solid hedge just because their landing point is clear.
	var pieces:=maxi(1,ceili(displacement.length()/6.0))
	var piece:=displacement/pieces
	for i in pieces:
		var next:=Land.move(f.layout,f.p,piece,f.BODY)
		if f.flight_blocked(f.p,next,f.BODY) or next.distance_to(f.p+piece)>.1:
			f.collision_seconds+=.01
			trip.bonus_until=0.0
			trip.shelter_end=0.0
			break
		f.p=next

func _known_route(m,target: String,shorten: bool) -> float:
	var f=m.field
	var trail: Array=trip.trail
	if trail.is_empty(): return 0
	var at: Vector2=points[target]
	var closest:=0
	var best:=INF
	for i in trail.size():
		var point:=Vector2(trail[i][0],trail[i][1])
		if point.distance_to(at)<best:
			best=point.distance_to(at)
			closest=i
	var path: Array[Vector2]=[f.p]
	for i in range(trail.size()-1,closest-1,-1):
		path.append(Vector2(trail[i][0],trail[i][1]))
	path.append(at)
	var length:=0.0
	var current:=0
	while current<path.size()-1:
		var next:=current+1
		if shorten:
			for j in range(path.size()-1,current,-1):
				if f.clear_line(path[current],path[j]) and not f.flight_blocked(path[current],path[j],f.BODY):
					next=j
					break
		length+=path[current].distance_to(path[next])
		current=next
	return length

func _on_old_path(m,heading: Vector2=Vector2.ZERO) -> bool:
	var path: Array=memory.paths.get(m.area,[])
	if path.size()<2: return false
	var f=m.field
	for i in range(1,path.size()):
		var a:=Vector2(path[i-1][0],path[i-1][1])
		var b:=Vector2(path[i][0],path[i][1])
		if Land.segment_distance(f.p,a,b)<38 and (heading.is_zero_approx() or heading.dot(a.direction_to(b))>.8):
			return true
	return false

func before_step(m,dt: float,move: Vector2,collect: bool=false) -> void:
	var f = m.field
	if points.is_empty(): _rebuild(m)
	bloom.before_step(m,dt,move,collect)
	f.manoeuvre_velocity=null
	if not active or trip.is_empty(): return
	previous = f.p
	previous_velocity = f.v
	last_speed = f.v.length()
	before_collision = f.collision_seconds
	motion_input = move
	f.flight_speed_factor = 1.0
	f.flight_energy_factor = 1.0
	var desired := move.normalized()
	var wind := _wind(f)
	if trip.get("boost_site","")=="draft" and Land.segment_distance(f.p,points.fork,points.far)>85:
		trip.bonus_until=0.0
	if f.elapsed < trip.bonus_until and not desired.is_zero_approx():
		if absf(rad_to_deg(desired.angle_to(Vector2.from_angle(trip.bonus_dir)))) <= float(trip.angle):
			f.flight_speed_factor = trip.speed
			f.flight_energy_factor = trip.drain
		else: trip.bonus_until = 0.0
	var lane := Land.segment_distance(f.p,points.near,points.fork)
	if m.area == "pond" and lv("flight_waterline") and lane < 42:
		f.flight_energy_factor = minf(f.flight_energy_factor,param("flight_waterline"))
	if m.area == "forest" and lv("flight_canopy") and lane < 85 and (f.p-Geometry2D.get_closest_point_to_segment(f.p,points.near,points.fork)).dot(wind)>0:
		f.flight_energy_factor = minf(f.flight_energy_factor,param("flight_canopy"))
	if m.area == "hedge" and lv("flight_lee") and lane < 44:
		f.flight_energy_factor = minf(f.flight_energy_factor,param("flight_lee"))
	if lv("flight_oldpath") and _on_old_path(m,desired):
		f.flight_energy_factor=minf(f.flight_energy_factor,param("flight_oldpath"))
	if m.area=="forest" and lv("flight_nearpass") and not desired.is_zero_approx():
		for id in ["near","fork","side"]:
			var radial: Vector2=f.p-points[id]
			var radius:=param("flight_nearpass")
			if radial.length()<radius or radial.length()>65 or absf(desired.dot(radial.normalized()))>.48 or last_speed<30: continue
			var tangent:=radial.normalized().orthogonal()
			if tangent.dot(desired)<0:tangent=-tangent
			var turn:=clampf(f.v.angle_to(tangent),-last_speed*dt/radius,last_speed*dt/radius)
			f.manoeuvre_velocity=f.v.rotated(turn)
			break
	if lv("flight_airbrake") and not f.charging and last_speed>=f.SPEED*.8 and desired.dot(f.v.normalized())<-.82:
		trip.brake=true
	if trip.get("brake",false):
		if f.burst_left>0 or last_speed<.5 or not desired.is_zero_approx() and desired.dot(f.v.normalized())>.15:
			trip.brake=false
		else:
			f.manoeuvre_velocity=f.v.move_toward(Vector2.ZERO,dt*f.SPEED/param("flight_airbrake"))
	if m.area=="forest" and lv("flight_fern") and desired.is_zero_approx() and f.p.distance_to(points.leaf_b)<param("flight_fern"):
		f.manoeuvre_velocity=f.v.move_toward(Vector2.ZERO,dt*2500)
	if m.area=="hedge" and lv("flight_sill") and desired.is_zero_approx() and f.p.distance_to(points.fork)<param("flight_sill"):
		f.manoeuvre_velocity=f.v.move_toward(Vector2.ZERO,dt*3000)
	var windy: bool=f.p.distance_to(points.fork)<150 or (lv("flight_signchain") and (f.p.distance_to(points.near)<95 or f.p.distance_to(points.side)<95))
	if windy and not desired.is_zero_approx():
		if f.burst_left>0 and not trip.get("last_burst",false) and desired.dot(wind)<-.4 and lv("flight_bursts"):
			trip.shelter_end=f.elapsed+param("flight_bursts")
		if lv("flight_headland") and returning(f) and _on_old_path(m,desired) and desired.dot(wind)<-.4 and use_once("headland"):
			trip.shelter_end=f.elapsed+param("flight_headland")
		_shift(f,wind*dt*(11 if f.elapsed<trip.shelter_end else 22))
	else: trip.shelter_end=0.0
	trip.last_burst=f.burst_left>0
	if m.area=="hedge" and f.elapsed<trip.thread_end:
		var axis:=Vector2.RIGHT
		if absf(f.p.x-float(points.fork.x))>60 or absf(f.p.y-float(points.fork.y))>36:
			trip.thread_end=0.0
		else:
			f.manoeuvre_velocity=axis*desired.dot(axis)*f.SPEED

func after_step(m,dt: float,move: Vector2) -> void:
	bloom.after_step(m,dt,move)
	if not active or trip.is_empty(): return
	var f = m.field
	if f.collision_seconds > before_collision:
		trip.bonus_until=0.0
		trip.shelter_end=0.0
		trip.thread_end=0.0
		trip.gust_end=-100.0
		trip.last_gust=""
		trip.turns.clear()
		trip.canopy_bank.clear()
	f.energy=minf(f.energy,f.max_energy()-trip.reserved)
	var distance:=previous.distance_to(f.p)
	trip.furthest=maxf(trip.furthest,f.p.distance_to(points.entry))
	trip.trail_length+=distance
	var tail: Array=trip.trail.back()
	if f.p.distance_to(Vector2(tail[0],tail[1]))>=54.0:
		trip.trail.append([f.p.x,f.p.y])
		if trip.trail.size()>320: trip.trail.remove_at(1)
	var inside := []
	for id in points:
		var rad := 52.0 if id in ["near","fork","side"] else 38.0
		if f.p.distance_to(points[id]) < rad:
			inside.append(id)
			if id not in trip.inside: _enter_mark(m,id)
	for id in trip.inside:
		if id in inside: continue
		if id=="far": trip.honey_left_far=_has_trip_honey(m)
		if id in ["entry","leaf_a","leaf_b"] and lv("flight_launch") and f.face.dot(points.near.direction_to(points.fork))>.6 and use_once("launch_"+id):
			_boost(f,param("flight_launch"),1.35,1,points.near.direction_to(points.fork),50)
		if m.area=="hedge" and id in ["fork","near"] and lv("flight_exitgust") and f.face.dot(_wind(f))>.8 and use_once("exit_"+id):
			_boost(f,param("flight_exitgust"),1.4,1,_wind(f),35)
	if trip.seen_far and "far" not in inside: trip.departed_far=true
	if trip.dew>0 and trip.leaf_id not in inside and f.p.distance_to(points.entry)>float(trip.leaf_distance)+48: trip.leaf_departed=true
	if trip.get("honey_left_far",false) and not _has_trip_honey(m):
		trip.honey_left_far=false
		trip.proof_marks=0
		trip.proof=false
	var leaf: String=""
	for id in ["leaf_a","leaf_b","side"]:
		if id in inside: leaf=id
	if leaf!="" and f.v.length()<22 and lv("perch"):
		if leaf!=trip.rest_at: trip.stopped=0.0
		trip.rest_at=leaf
		trip.stopped+=dt
		if trip.stopped >= (1.5 if lv("perch")==1 else 1.0) and trip.rests<lv("perch") and use_once("rest_"+leaf):
			var amount:=8 if lv("perch")==1 else 12
			if trip.rests>0 and lv("flight_relayrest") and trip.last_leaf!=leaf and float(trip.trail_length)-float(trip.last_rest_length)>=180 and use_once("relayrest"):
				amount+=int(param("flight_relayrest"))
			_change_energy(f,amount)
			trip.last_leaf=leaf
			trip.last_rest_length=trip.trail_length
			trip.rests+=1
			f.last_action="露叶歇脚 · 回翼 %d" % amount
	else:
		trip.stopped=0.0
		trip.rest_at=""

	if lv("bank") or lv("flight_corner"):
		for id in ["near","fork","side"]:
			if f.p.distance_to(points[id]) > 60 or last_speed<30 or f.collision_seconds>before_collision:
				trip.turns.erase(id)
				trip.canopy_bank.erase(id)
				continue
			if not trip.canopy_bank.has(id): trip.canopy_bank[id]=last_speed
			var a: Vector2 = previous-points[id]
			var b: Vector2 = f.p-points[id]
			if minf(a.length(),b.length()) < 15: continue
			trip.turns[id] = trip.turns.get(id,0.0)+rad_to_deg(a.angle_to(b))
			if lv("bank") and absf(trip.turns[id]) >= (65 if lv("bank")==1 else 55) and _count_used("bank_") < lv("bank")+1 and use_once("bank_"+id):
				_change_energy(f,lv("bank")+1)
				f.last_action = "绕桩回翼"
			if lv("flight_corner") and absf(trip.turns[id])>30 and not move.is_zero_approx():
				f.v = move.normalized()*maxf(f.v.length(),float(trip.canopy_bank[id])*param("flight_corner")*.01)
	trip.inside = inside

func _count_used(prefix: String) -> int:
	return trip.used.filter(func(key):return str(key).begins_with(prefix)).size()

func _enter_mark(m,id: String) -> void:
	var f = m.field
	var inward: Vector2 = f.p.direction_to(points.entry)
	var outgoing: Vector2 = points.near.direction_to(points.fork)
	if id not in trip.visited: trip.visited.append(id)
	if id == "far":
		trip.seen_far = true
		trip.home_marks=1
	if id in NODES and (trip.actual_route.is_empty() or trip.actual_route.back()!=id):
		trip.actual_route.append(id)
		if trip.actual_route.size()>24: trip.actual_route.pop_front()
	if returning(f) and trip.get("departed_far",false):
		var ordered:=["far","fork","near"]
		if trip.home_marks<ordered.size() and id==ordered[trip.home_marks]:
			trip.home_marks+=1
			if trip.home_marks==3 and lv("homewind"):
				_boost(f,3 if lv("homewind")==1 else 4.5,1,.35 if lv("homewind")==1 else .2,inward,90)
				trip.gust_end=trip.bonus_until
				trip.last_gust=id
		elif lv("flight_relaywind") and id in ["leaf_a","leaf_b","ring_a","ring_b","near","fork","entry"] and trip.last_gust!="" and id!=trip.last_gust and f.elapsed>=trip.gust_end and f.elapsed-trip.gust_end<=param("flight_relaywind") and use_once("nextwind_"+id):
			_boost(f,3 if lv("homewind")==1 else 4.5,1,.35 if lv("homewind")==1 else .2,inward,75)
			trip.gust_end=trip.bonus_until
			trip.last_gust=id
	var plan: Array=trip.route
	if trip.get("departed_far",false) and trip.get("honey_left_far",false) and lv("flight_ringreturn") and not trip.proof and plan.size()>=2 and _has_trip_honey(m) and trip.proof_marks<plan.size() and id==plan[trip.proof_marks]:
		trip.proof_marks+=1
		if trip.proof_marks==plan.size():
			trip.proof=true
			_boost(f,4.0 if plan.size()==3 else 2.0,1.4,1.0,inward,90)
			f.last_action="归航风标齐了 · 带蜜返回入口"

	if id=="ring_a" and f.face.dot(outgoing)>.7: trip.ring_at = f.elapsed
	if id=="ring_b" and lv("slalom") and f.face.dot(outgoing)>.7 and f.elapsed-trip.ring_at <= (2.2 if lv("slalom")==1 else 3.0):
		_boost(f,1.2 if lv("slalom")==1 else 1.8,1.5 if lv("slalom")==1 else 1.65,1,outgoing,80)
		trip.ring_at = -100.0
		f.last_action = "穿过两枚芦环"
	if id=="near" and lv("glide"):
		var tolerance := param("flight_windcone") if lv("flight_windcone") else 30.0
		var wind := _wind(f)
		if absf(rad_to_deg(f.face.angle_to(wind)))<=tolerance:
			_boost(f,1.8 if lv("glide")==1 else 2.6,1.25 if lv("glide")==1 else 1.35,.75 if lv("glide")==1 else .65,wind,tolerance)
	if id=="fork":
		trip.fork_time = f.elapsed
		if m.area=="forest" and lv("flight_draft"):
			_boost(f,param("flight_draft"),1.4,1,points.fork.direction_to(points.far),65)
			trip.boost_site="draft"
	if m.area=="forest" and id in ["near","ring_a","ring_b","fork"] and lv("flight_knothop"):
		var chain := ["near","ring_a","ring_b","fork"]
		if id=="near" and "branch_near" not in trip.used: trip.branch_chain=[]
		if trip.branch_chain.size()<chain.size() and id==chain[trip.branch_chain.size()] and f.face.dot(outgoing)>.5 and use_once("branch_"+id):
			trip.branch_chain.append(id)
			var length: int=trip.branch_chain.size()
			if length>=2 and length<=lv("flight_knothop")+1: _boost(f,length*.5,1.45,1,outgoing,80)
	if m.area=="hedge":
		if lv("flight_longturn") and id in ["side","fork","near"] and returning(f):
			var order:=["side","fork","near"]
			if trip.bend_chain.size()<order.size() and order[trip.bend_chain.size()]==id:
				trip.bend_chain.append(id)
				if trip.bend_chain.size()==2: _change_energy(f,2 if lv("flight_longturn")==1 else 3)
				elif trip.bend_chain.size()==3 and lv("flight_longturn")==3: _change_energy(f,2)

func _has_trip_honey(m) -> bool:
	return m.campaign_economy.goods.quantity(m.campaign_economy.G.HAND,{"area":m.area,"trip":m.trip_index})>0

func harvest(m,id: int,assisted: bool) -> void: bloom.harvest(m,id,assisted)

func finish_trip(m,rescued: bool) -> void:
	bloom.finish_trip(m,rescued)
	if not rescued and not trip.is_empty():
		if trip.proof and _has_trip_honey(m) and m.field.at_entry(): m.earn_garden_proof("flight_ringreturn")
		var familiar: Array=memory.known.get(m.area,[])
		for id in trip.visited:
			if id in WIND_POSTS and id not in familiar: familiar.append(id)
		for mark in WIND_POSTS:
			if NODES[mark] in m.field.visits and mark not in familiar: familiar.append(mark)
		memory.known[m.area]=familiar
		var route: Array=trip.actual_route
		var farthest: String="far" if "far" in route else "side" if "side" in route else "fork" if "fork" in route else "near"
		if route.has(farthest):
			var home_route:=route.slice(route.rfind(farthest))
			if home_route.back()!="entry": home_route.append("entry")
			memory.routes[m.area]=home_route.slice(maxi(0,home_route.size()-24))
			# Save the flown centreline, including real bends around hedge walls.
			var trail: Array=trip.trail
			var closest:=0
			var best:=INF
			for i in trail.size():
				var distance:=Vector2(trail[i][0],trail[i][1]).distance_to(points[farthest])
				if distance<=best:
					best=distance
					closest=i
			var home_path:=trail.slice(closest)
			home_path.append([m.field.p.x,m.field.p.y])
			memory.paths[m.area]=home_path.slice(maxi(0,home_path.size()-160))
	trip = {}
	points.clear()

func _option(id: String,label: String,detail: String) -> Dictionary:
	return {"id":id,"label":label,"detail":detail}

func actions(m) -> Array:
	var result: Array = bloom.actions(m)
	if m.at_home():
		if m.skill_level("flight_sparebeat"): result.append(_option("reserve","预留返程体力","已预留" if memory.reserve else "下一趟锁住一部分体力，途中手动解开"))
		if m.skill_level("flight_ringreturn"):
			for area in AREAS:
				var familiar: Array=memory.known.get(area,[])
				for route in ["fork,near","side,near","side,fork","side,fork,near","fork,side,near","near,side","near,fork"]:
					var marks:=Array(route.split(","))
					if marks.size()>m.skill_level("flight_ringreturn")+1: continue
					if not marks.all(func(id): return id in familiar): continue
					var labels:=PackedStringArray()
					for id in marks: labels.append(TITLES[id])
					result.append(_option("route/"+area+"/"+route,m.area_title(area)+" · "+" → ".join(labels),"到远端取本区蜜；同趟带蜜按序经过所选标记，再亲自返巢。"))
		return result
	var f = m.field
	if trip.is_empty(): return result
	if float(trip.reserved)>0 and f.departed and f.face.dot(f.p.direction_to(points.entry))>.2: result.append(_option("release","解开返程留力","取回预留的 %d 点" % trip.reserved))
	if lv("flight_bearing"): result.append(_option("bearing","估算返巢余力","对照已走的路线估算体力"))
	if lv("flight_cutover") and not _on_old_path(m): result.append(_option("cutover","查看备选路标","查看已经过的下一个路标"))
	if m.area=="pond" and lv("flight_crossread") and "fork" in trip.inside and 6.0-fmod(f.elapsed,6)<=param("flight_crossread"):
		result.append(_option("next_wind","看水纹风向","看下次分风的方向"))
	if m.area=="hedge" and lv("flight_webwind") and f.p.distance_to(points.fork)<param("flight_webwind"): result.append(_option("wind","看网丝风向","观察分岔处的网丝"))
	if lv("flight_signchain"):
		var signs: Array=memory.signs.get(m.area,[])
		for mark in WIND_POSTS:
			if mark not in trip.inside or mark not in trip.visited: continue
			if mark in signs or signs.size()<lv("flight_signchain"):
				result.append(_option("sign/"+mark,"收起风记 · "+TITLES[mark] if mark in signs else "留下风记 · "+TITLES[mark],"每区可记 %d 处。下次回到本区可读当趟风向。" % lv("flight_signchain")))
	if lv("flight_leafreserve"):
		for id in ["leaf_a","leaf_b"]:
			if id=="leaf_b" and lv("flight_leafreserve")<2: continue
			if id in trip.inside and f.departed and f.v.length()<22 and ("dew_spent" not in trip.used or (trip.dew>0 and id==trip.leaf_id and trip.leaf_departed)):
				result.append(_option("dew/"+id,"归途叶 · 取回露力" if trip.dew>0 else "归途叶 · 寄存露力","须回到同一片叶台，再取回原有体力。"))
	if m.area=="forest":
		if lv("flight_twig") and "side" in trip.inside and f.v.length()<30 and "spring" not in trip.used: result.append(_option("spring","弹枝起步","沿当前朝向弹出"))
		if lv("flight_forkwind") and f.elapsed-trip.fork_time <= param("flight_forkwind"): result.append(_option("switch","换入支路风流","沿分岔进入侧枝"))
	if m.area=="hedge":
		if lv("flight_threadgate") and "fork" in trip.inside and absf(f.p.y-float(points.fork.y))<=25: result.append(_option("fold","收翼穿门","沿篱门轴线收翼前进"))
		if lv("flight_silkbend") and f.elapsed-trip.fork_time<=param("flight_silkbend"): result.append(_option("switch","丝标换向","沿篱边转向下方花巷"))
		if lv("flight_veer") and ("near" in trip.inside or "fork" in trip.inside):
			for side in ["up","down"]: result.append(_option("veer/"+side,"沿篱侧滑 · "+("上" if side=="up" else "下"),"横移时保留前向；碰到枝篱就停。"))
	return result

func perform(m,id: String) -> String:
	if not actions(m).any(func(a):return a.id == id): return ""
	if id.begins_with("route/"):
		memory.selected_area=id.get_slice("/",1)
		memory.selected=Array(id.get_slice("/",2).split(","))
		return "本趟归航顺序已记下"
	if id=="reserve":
		memory.reserve = not memory.reserve
		return "下趟预留返程体力" if memory.reserve else "下趟携带全部体力"
	var f = m.field
	if id.begins_with("sign/"):
		var mark:=id.get_slice("/",1)
		var signs: Array=memory.signs.get(m.area,[])
		var dates: Dictionary=memory.sign_dates.get(m.area,{})
		if mark in signs:
			signs.erase(mark)
			dates.erase(mark)
		else:
			signs.append(mark)
			dates[mark]=m.trip_index
		memory.sign_dates[m.area]=dates
		memory.signs[m.area]=signs
		return "%s · 本区风记 %d / %d" % [TITLES[mark],signs.size(),lv("flight_signchain")]
	match id:
		"release":
			var amount: float = trip.reserved
			trip.reserved = 0.0
			_change_energy(f,amount)
			return "取回 %d 点体力" % amount
		"spring":
			use_once("spring")
			_shift(f,f.face*param("flight_twig"))
			return "借枝梢起步"
		"switch":
			trip.fork_time = -100.0
			var branch_dir: Vector2 = points.fork.direction_to(points.side)
			_boost(f,1.0,1.45,1,branch_dir,65)
			f.v = branch_dir*f.SPEED
			return "已换入支路"
		"fold":
			trip.thread_end = f.elapsed+param("flight_threadgate")
			f.v = Vector2(signf(f.face.x)*f.SPEED,0)
			return "沿篱门收翼"
		"veer/up","veer/down":
			_shift(f,(Vector2.UP if id.ends_with("up") else Vector2.DOWN)*param("flight_veer"))
			return "沿篱侧滑"
		"wind","next_wind":
			var upcoming:=id=="next_wind"
			return "%s风向%s；%.1f 秒后换向" % ["下一股" if upcoming else "当前", "右下" if _wind(f,upcoming).y>0 else "右上",6.0-fmod(f.elapsed,6)]
		"cutover":
			var known: Array=[]
			for mark in trip.visited:
				if mark in NODES and mark not in trip.inside: known.append(mark)
			if known.is_empty(): return ""
			known.reverse()
			known=known.slice(0,lv("flight_cutover"))
			trip.cut_index=(int(trip.cut_index)+1)%known.size()
			var mark: String=known[trip.cut_index]
			trip.nav_target=mark
			var dist:=_known_route(m,mark,true)
			return "%s · 可飞路程 %.0f · 预计 %.1f 点体力" % [TITLES[mark],dist,dist/f.SPEED]
		"bearing":
			var dist:=_known_route(m,"entry",false)
			var estimate:=dist/float(f.SPEED)
			if lv("flight_bearing")>=3:
				var remains:=minf(estimate,maxf(0,float(trip.bonus_until)-f.elapsed))
				estimate-=remains*(1.0-f.flight_energy_factor)
			var note: String=" · 已飞过的近路 %.1f 点" % (_known_route(m,"entry",true)/f.SPEED) if lv("flight_bearing")>=2 else ""
			return "原路约 %.0f 距离 · %.1f 点体力%s" % [dist,estimate,note]
	if id.begins_with("dew/"):
		var leaf := id.get_slice("/",1)
		if trip.dew>0:
			if trip.leaf_id != leaf or not trip.leaf_departed: return ""
			_change_energy(f,trip.dew)
			trip.dew = 0.0
			return "从归途叶取回体力"
		if f.energy<=1.0 or not use_once("dew_spent"): return ""
		trip.dew=clampf(f.energy-1,0,4*lv("flight_leafreserve"))
		trip.leaf_departed=false
		trip.leaf_distance=f.p.distance_to(points.entry)
		trip.leaf_id = leaf
		f.energy -= trip.dew
		return "露力已寄在这片叶上"
	return bloom.perform(m,id)

func markers(m) -> Array:
	var result: Array = bloom.markers(m)
	if not active or m.field==null: return result
	for id in TITLES:
		var title: String = TITLES[id]
		if id.begins_with("ring") and not lv("slalom"): continue
		if id.begins_with("leaf") and not (lv("perch") or lv("flight_leafreserve")): continue
		if id in memory.signs.get(m.area,[]):
			if int(memory.sign_dates.get(m.area,{}).get(id,-1))==m.trip_index: title+=" · 风记已系"
			else: title += " ↘" if _wind(m.field).y>0 else " ↗"
		if trip.get("nav_target","")==id: title+=" · 备选归路"
		if id=="fork" and m.area=="pond" and lv("flight_crossread") and 6.0-fmod(m.field.elapsed,6) <= param("flight_crossread"):
			title += " · 下一股 ↘" if _wind(m.field,true).y>0 else " · 下一股 ↗"
		if id in trip.get("route",[]) and trip.get("proof_marks",0)<trip.route.size() and trip.route[trip.proof_marks]==id:
			title+=" · 归航下一标"
		result.append({"p":site(m,id),"label":title,"kind":"ring" if id.begins_with("ring") else "leaf"})
	var lane_title: String="贴水航段" if m.area=="pond" and lv("flight_waterline") else "树冠背风段" if m.area=="forest" and lv("flight_canopy") else "双篱风影" if m.area=="hedge" and lv("flight_lee") else ""
	if lane_title!="":
		for weight in [.18,.48,.78]:
			result.append({"p":points.near.lerp(points.fork,weight),"label":lane_title,"kind":"leaf"})
	return result

func snapshot() -> Dictionary:
	return {"trip":trip,"memory":memory,"bloom":bloom.snapshot()}.duplicate(true)

func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("trip") is Dictionary or not data.get("memory") is Dictionary: return false
	var mem: Dictionary = data.memory
	if not mem.get("routes") is Dictionary or not mem.get("signs") is Dictionary or not mem.get("reserve") is bool or not mem.get("selected") is Array: return false
	if mem.selected.size() not in [0,2,3] or not mem.get("known",{}) is Dictionary or mem.get("selected_area","") not in ["","pond","meadow","forest","hedge"]: return false
	for map in [mem.signs,mem.get("known",{})]:
		for area in map:
			if area not in AREAS or not map[area] is Array or map[area].size()>3: return false
			for id in map[area]:
				if id not in WIND_POSTS or map[area].count(id)!=1: return false
	for id in mem.selected:
		if id not in ["near","fork","side"] or mem.selected.count(id)!=1: return false
	for route in mem.routes.values():
		if not route is Array or route.size()>24: return false
		for id in route:
			if id not in NODES: return false
	if not data.trip.is_empty():
		for key in ["used","visited","inside","turns","reserved","proof_marks","actual_route","gust_end","returning","track","branch_chain","branch_chain","stopped","bonus_until","speed","drain","bonus_dir","angle","home_marks","proof","dew","leaf_id","seen_far","shelter_end","fork_time","veer_end","thread_end","cut_index","ring_at","rests","bend_chain"]:
			if not data.trip.has(key): return false
		for key in ["used","visited","inside","actual_route","branch_chain","bend_chain"]:
			if not data.trip[key] is Array or data.trip[key].size()>512: return false
		for key in ["reserved","dew","bonus_until","speed","drain","stopped","proof_marks","home_marks"]:
			if typeof(data.trip[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(data.trip[key]) or data.trip[key]<0: return false
	if not mem.get("paths",{}) is Dictionary or not mem.get("sign_dates",{}) is Dictionary: return false
	for area in mem.get("paths",{}):
		if area not in AREAS or not _valid_path(mem.paths[area],160): return false
	for area in mem.get("sign_dates",{}):
		if area not in AREAS or not mem.sign_dates[area] is Dictionary: return false
		for mark in mem.sign_dates[area]:
			if mark not in WIND_POSTS or typeof(mem.sign_dates[area][mark]) not in [TYPE_INT,TYPE_FLOAT]: return false
	var next_trip: Dictionary=data.trip.duplicate(true)
	if not next_trip.is_empty():
		var track: Variant=next_trip.get("trail")
		if not _valid_path(track,320): return false
		if not next_trip.get("route") is Array or next_trip.route.size() not in [0,2,3] or next_trip.proof_marks>next_trip.route.size(): return false
		for mark in next_trip.route:
			if mark not in WIND_POSTS or next_trip.route.count(mark)!=1:return false
		for name in ["departed_far","leaf_departed","brake","last_burst","honey_left_far","proof"]:
			if not next_trip.get(name) is bool:return false
		for name in ["trail_length","last_rest_length","leaf_distance","furthest"]:
			if typeof(next_trip.get(name)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(next_trip[name]) or next_trip[name]<0:return false
		if next_trip.reserved>9 or next_trip.dew>8 or next_trip.home_marks>3:return false
		if next_trip.proof and (not next_trip.honey_left_far or next_trip.route.size()<2 or next_trip.proof_marks!=next_trip.route.size()):return false
		for name in ["visited","inside"]:
			for key in next_trip[name]:
				if key not in TITLES:return false
		for key in next_trip.actual_route:
			if key not in NODES:return false
	if not bloom.restore(data.get("bloom")):return false
	memory=mem.duplicate(true)
	memory.get_or_add("known",{})
	memory.get_or_add("paths",{})
	memory.get_or_add("sign_dates",{})
	memory.get_or_add("selected_area","")
	trip=next_trip
	points.clear()
	return true


static func _valid_path(path: Variant,limit: int) -> bool:
	if not path is Array or path.is_empty() or path.size()>limit: return false
	for pair in path:
		if not pair is Array or pair.size()!=2: return false
		for coord in pair:
			if typeof(coord) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(coord)): return false
	return true
