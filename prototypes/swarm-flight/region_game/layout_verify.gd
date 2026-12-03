extends SceneTree
const Natural = preload("res://region_game/layout.gd")
const Collision = preload("res://region_greybox/layout.gd")
const Field = preload("res://region_game/field.gd")
var checks := 0
var failures: Array[String] = []

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr("FAIL "+label)

func _initialize() -> void:
	for region in ["pond","violet"]: verify(region)
	_verify_pond_jar()
	_verify_pond_fiber()
	print("REGIONAL_LAYOUT checks=%d failures=%d" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)

func verify(region: String) -> void:
	var layout: Dictionary = Natural.build(region)
	var legacy: Dictionary = Collision.build(region)
	var coast: PackedVector2Array = layout.coast
	check(layout == Natural.build(region),region+" fixed authored shore, independent of visit seed")
	var targets_match: bool = layout.edges == legacy.edges
	for i in layout.nodes.size():
		targets_match = targets_match and layout.nodes[i].p.is_equal_approx(legacy.nodes[i].p * Natural.GROUND_SCALE)
	check(targets_match,region+" five targets follow the enlarged four-edge route")
	check(layout.edges == [Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(2,4)],region+" one inward route and one short pocket, no loop")
	check(not layout.has("weather") and not layout.has("shelters"),region+" no weather or alternate route states")
	check(coast.size()>150 and not Geometry2D.triangulate_polygon(coast).is_empty(),region+" natural outline is renderable")
	check(_simple(coast),region+" no self intersections or folded coastal collision")
	check(layout.bounds.size.x>2200,region+" overall map still needs sustained camera travel")
	var boundary_ok := true
	var max_segment := 0.0
	for i in coast.size():
		var a: Vector2 = coast[i]
		var b: Vector2 = coast[(i+1)%coast.size()]
		max_segment = maxf(max_segment,a.distance_to(b))
		var middle := (a+b)*.5
		var inward := (b-a).normalized().orthogonal()
		if not Geometry2D.is_point_in_polygon(middle+inward*2,coast): inward = -inward
		boundary_ok = boundary_ok and Collision.walkable(layout,middle+inward*2,0)
		boundary_ok = boundary_ok and not Collision.walkable(layout,middle-inward*2,0)
		boundary_ok = boundary_ok and not Collision.walkable(layout,middle+inward*8,16)
		boundary_ok = boundary_ok and Collision.walkable(layout,middle+inward*22,16)
		boundary_ok = boundary_ok and layout.bounds.has_point(a)
	check(boundary_ok,region+" exact displayed coast and 16px body margin agree on both sides")
	check(max_segment<24*Natural.GROUND_SCALE,region+" boundary contains no long straight mesh spans")
	var lane_ok := true
	var main_length := 0.0
	var widths: Array[float] = []
	for i in layout.paths.size():
		var path: PackedVector2Array = layout.paths[i]
		var edge: Vector2i = layout.edges[i]
		check(path[0] == layout.nodes[edge.x].p and path[-1] == layout.nodes[edge.y].p,region+" graph endpoints still match real targets")
		var backwards := Collision.path_between(layout,edge.y,edge.x)
		check(backwards[0] == path[-1] and backwards[-1] == path[0],region+" return uses the same open route")
		var normal := (path[-1]-path[0]).normalized().orthogonal()
		var offsets: Array = [-100.0,0.0,100.0] if i<3 else [-35.0,0.0,35.0]
		for step_index in 31:
			var at: Vector2 = path[0].lerp(path[-1],float(step_index)/30)
			for offset in offsets:
				lane_ok = lane_ok and Collision.walkable(layout,at+normal*offset,16)
		if i<3:
			main_length += path[0].distance_to(path[-1])
			for t in [.2,.4,.6,.8]:
				var centre: Vector2 = path[0].lerp(path[-1],t)
				widths.append(_ray_width(layout,centre,normal))
		var at: Vector2 = path[0]
		for j in range(1,path.size()): at = Collision.move(layout,at,path[j]-at)
		check(at.distance_to(path[-1])<.1,region+" swept body reaches target along main/pocket path")
	check(lane_ok,region+" broad body-clear main lanes and pocket remain connected")
	check(main_length>1900*Natural.GROUND_SCALE and main_length<2200*Natural.GROUND_SCALE,region+" preserves useful inward travel distance")
	var smallest := INF
	var largest := 0.0
	for width in widths:
		smallest = minf(smallest,width)
		largest = maxf(largest,width)
	check(largest-smallest>70,region+" narrow and broad reaches have materially different widths")
	var sources_ok := true
	for cluster in layout.clusters:
		for anchor in cluster.anchors:
			for i in 12:
				sources_ok = sources_ok and Collision.walkable(layout,anchor+Vector2.from_angle(TAU*float(i)/12)*45,32)
	for item in layout.material_spawns:
		for x in [-18.0,0.0,18.0]: sources_ok = sources_ok and Collision.walkable(layout,item.p+Vector2(x,0),24)
	check(sources_ok,region+" all legacy potential resource positions remain approachable")
	for node in layout.nodes: check(Collision.walkable(layout,node.p,32),region+" stable target centre has flight clearance")
	var entry: Vector2 = layout.nodes[0].p
	var stopped := Collision.move(layout,entry,Vector2(-3000,-2000))
	check(Collision.walkable(layout,stopped,16),region+" large movement cannot tunnel across shore")
	check(not Collision.walkable(layout,Vector2(-5000,-5000),-50),region+" optional polygon always rejects outside points")
	# Old greybox data must continue down its original capsule path unchanged.
	check(not legacy.has("coast") and Collision.walkable(legacy,entry) and not Collision.walkable(legacy,entry+Vector2(-400,0)),region+" old greybox layout keeps original collision contract")
	_verify_west(region)
	_verify_grid(layout,region)
	print("REGIONAL_SHORE %s vertices=%d main_length=%.1f sampled_width=%.0f..%.0f" % [region,coast.size(),main_length,smallest,largest])

func _verify_west(region: String) -> void:
	var field = Field.new()
	field._configure_trip(region,0,2,false)
	if region=="violet":
		# This real seed puts a flower on a native polygon-test ray through a vertex.
		var eastern_flower: Vector2 = field.flowers[30].p
		check(eastern_flower.x>2000 and Collision.walkable(field.layout,eastern_flower,55),region+" east flower remains reachable after the west outline changes")
	var entry: Vector2 = field.p
	for i in 100: field.step(.05,Vector2.LEFT,false)
	var min_screen_x: float = field.p.x * Natural.FIELD_ZOOM
	check(min_screen_x>=36.0 and field.p.x<entry.x-100.0,region+" sustained westward flight keeps the full bee on the painted screen")
	print("WEST_EDGE %s westmost_screen_x=%.2f after 5s left" % [region,min_screen_x])
	for version in [1,2]:
		var previous := Natural.build(region,false)
		var old: Dictionary = field.snapshot()
		if version == 1:
			old.erase("space_version")
			for flower in old.flowers: flower.p /= Natural.GROUND_SCALE
			for item in old.materials:
				item.anchor /= Natural.GROUND_SCALE
				item.p = item.anchor
		else:
			old.space_version = 2
			previous = Natural.expand(previous,false)
		if region == "pond":
			var old_sites := Field._seeded_flower_sites(Natural.build(region,false),old.trip_seed)
			for i in old.flowers.size():
				old.flowers[i].p = old_sites[i] if version == 1 else old_sites[i]*Natural.GROUND_SCALE
		var previous_entry: Vector2 = previous.nodes[0].p
		var westmost := Collision.move(previous,previous_entry,Vector2(-450,0))
		old.p = westmost
		var copy = Field.new()
		var loaded: bool = copy.restore(old)
		check(westmost.x<0 and loaded,region+" previously legal offscreen west coast migrates from space "+str(version))
		if not loaded: continue
		check(copy.p.x*Natural.FIELD_ZOOM>=36.0 and Collision.walkable(copy.layout,copy.p) and copy.p.distance_to(entry)>100 and old.p==westmost,region+" migration lands in visible near-west meadow without rewriting input")
		check(copy.energy==field.energy and copy.flowers==field.flowers and copy.materials==field.materials,region+" west migration preserves trip progress and resources")
		var latest: Dictionary = copy.snapshot()
		var restored = Field.new()
		check(restored.restore(latest) and restored.p==copy.p,region+" relocated save roundtrips exactly")
		var intact := old.duplicate()
		intact.p = previous_entry
		check(restored.restore(intact) and restored.p.is_equal_approx(entry),region+" still-valid west entry retained in space "+str(version))
		var corrupt := old.duplicate()
		corrupt.p = Vector2(-5000,previous_entry.y)
		check(not restored.restore(corrupt) and restored.p.is_equal_approx(entry),region+" impossible historical west location is rejected transactionally")
		latest.p = westmost
		check(not restored.restore(latest),region+" current profile cannot exploit migration to admit invalid positions")

func _verify_pond_jar() -> void:
	# Bounding box in world coordinates measured from the registered painting.
	var jar := Rect2(282.64,379.31,194.51,240.10)
	for seed_value in [1,2,5,8,16,32]:
		var field = Field.new()
		field.configure("pond",1,seed_value)
		var all_clear := true
		for flower in field.flowers:
			var plant := Rect2(flower.p - Vector2(38,42),Vector2(76,99))
			all_clear = all_clear and not jar.intersects(plant,true) and Collision.walkable(field.layout,flower.p,40)
		check(all_clear,"all 36 flower sites clear the painted jar and remain reachable, seed "+str(seed_value))

	# Recorded from the 0.32 package on trip 8. Site 0 is active from the start;
	# site 2 becomes active at full growth. Check both against an in-flight save.
	var current = Field.new()
	current._configure_trip("pond",1,8,false)
	current.set_supply_rank(2)
	current._after_nectar_picked(current.flowers[0])
	var expected: Dictionary = current.snapshot()
	var old := expected.duplicate(true)
	old.space_version = 3
	var old_sites := Field._seeded_flower_sites(Natural.build("pond",false),8)
	for i in old_sites.size(): old.flowers[i].p = old_sites[i]*Natural.GROUND_SCALE
	check(old.flowers[0].p == Vector2(483.095275879,607.839294434) and old.flowers[2].p == Vector2(358.928771973,614.980407715),"old jar sites match the recorded trip")
	var original := old.duplicate(true)
	var restored = Field.new()
	check(restored.restore(old),"genuine 0.32 jar sites accepted on an active trip")
	check(old == original and restored.snapshot() == expected,"migrate the obstructed sites, retaining stock/refill and the original save")
	var corrupt := old.duplicate(true)
	corrupt.flowers[2].p.x += 1
	check(not restored.restore(corrupt) and restored.snapshot() == expected,"invalid old site cannot pass jar migration or change live state")
	old.space_version = expected.space_version
	check(not restored.restore(old),"current save must already use the corrected sites")

func _verify_pond_fiber() -> void:
	for seed_value in range(1,33):
		var field = Field.new()
		field.configure("pond",0,seed_value)
		var clear := true
		for item in field.materials:
			var factor := .84 if item.band == "near" else 1.10 if item.band == "far" else 1.0
			var size := Vector2(176.0/300.0,1)*118.0*factor
			var husk := Rect2(item.anchor-size*Vector2(.77,.16),size)
			for flower in field.flowers:
				var plant := Rect2(flower.p-Vector2(38,42),Vector2(76,99))
				clear = clear and not plant.intersects(husk.grow(24),true)
		check(clear,"all 36 potential flowers clear all six fiber hosts with a visible gap on trip "+str(seed_value))

	var current = Field.new()
	current._configure_trip("pond",0,14,false)
	current._after_nectar_picked(current.flowers[6])
	var expected: Dictionary = current.snapshot()
	var old := expected.duplicate(true)
	old.space_version = 4
	# The six affected sites in a saved 0.32.1 trip. The other 30 retain their positions.
	var former := {6:Vector2(786.4613,550.1464),15:Vector2(1343.399,811.52924),
		17:Vector2(1419.937,940.563),32:Vector2(2372.1885,464.5553),
		33:Vector2(2505.2288,658.2838),35:Vector2(2513.545,781.5939)}
	for id in former: old.flowers[id].p = former[id]
	var host: Vector2 = current.materials[0].anchor
	check(old.flowers[6].p.distance_to(host)<34 and current.flowers[6].p.x<host.x and current.flowers[6].p.distance_to(host)>120,"trip 14 left flower stays on the left with room to see the seed head")
	check(current.flowers[8].p.is_equal_approx(Vector2(897.2338,613.0558)),"trip 14 right blue flower keeps its spot")
	var restored = Field.new()
	var original := old.duplicate(true)
	check(restored.restore(old) and restored.snapshot()==expected and old==original,"0.32.1 resumes with the six corrected sites and the same harvest state")
	old.flowers[6].p.x += 1
	check(not restored.restore(old) and restored.snapshot()==expected,"a shifted legacy position is rejected without changing play")
	check(restored.restore(expected) and restored.snapshot()==expected,"the corrected in-flight save round-trips exactly")

func _simple(points: PackedVector2Array) -> bool:
	for i in points.size():
		for j in range(i+2,points.size()):
			if i == 0 and j == points.size()-1: continue
			var intersection: Variant = Geometry2D.segment_intersects_segment(points[i],points[(i+1)%points.size()],points[j],points[(j+1)%points.size()])
			if intersection != null: return false
	return true

func _ray_width(layout: Dictionary,centre: Vector2,normal: Vector2) -> float:
	var width := 0.0
	for direction in [-1.0,1.0]:
		var distance := 0.0
		while distance<650 and Collision.walkable(layout,centre+normal*direction*(distance+4),0): distance += 4
		width += distance
	return width

func _verify_grid(layout: Dictionary,label: String) -> void:
	# Independent spatial flood, rather than accepting graph connectivity alone.
	var step := 36.0
	var origin: Vector2 = layout.bounds.position+Vector2.ONE*step*.5
	var cells := {}
	for y in ceili(layout.bounds.size.y/step):
		for x in ceili(layout.bounds.size.x/step):
			var key := Vector2i(x,y)
			if Collision.walkable(layout,origin+Vector2(key)*step,16): cells[key] = true
	var entry: Vector2 = layout.nodes[0].p
	var start := Vector2i(roundi((entry.x-origin.x)/step),roundi((entry.y-origin.y)/step))
	var seen := {start:true}
	var todo: Array[Vector2i] = [start]
	var cursor := 0
	while cursor<todo.size():
		var key: Vector2i = todo[cursor]
		cursor += 1
		for offset in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(1,1)]:
			var neighbor: Vector2i = key+offset
			if cells.has(neighbor) and not seen.has(neighbor):
				var middle := origin+(Vector2(key)+Vector2(neighbor))*step*.5
				if Collision.walkable(layout,middle,16):
					seen[neighbor] = true
					todo.append(neighbor)
	var targets_ok := true
	for node in layout.nodes:
		var key := Vector2i(roundi((node.p.x-origin.x)/step),roundi((node.p.y-origin.y)/step))
		targets_ok = targets_ok and seen.has(key)
	check(targets_ok and seen.size()>=cells.size()*.99,label+" spatial flood connects all targets and traversable reaches")
