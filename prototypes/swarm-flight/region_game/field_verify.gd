extends SceneTree
const RegionModel = preload("res://region_game/model.gd")
const Field = preload("res://region_game/field.gd")
const Layout = preload("res://region_greybox/layout.gd")
var checks := 0
var failures := 0
func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL "+label)
func earn_material(model) -> void:
	var field=model.field
	var guard=field.guards[2]
	var kind := "fiber" if model.area=="pond" else "resin"
	var before: int = model.materials[kind]
	while guard.hp>0:
		field.p=guard.position()+Vector2(-75,0)
		model.step(.05,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
	check(model.materials[kind]==before+1 and field.materials[2].taken and not field.materials[2].dropped,"final hit credits regional inventory at attack distance")
	field.p=field.layout.nodes[0].p
	check(model.transition_to("hub"),"return with the reward")

func check_material_economy() -> void:
	var m=RegionModel.new()
	m.coins=100
	m.materials.fiber=1
	check(m.buy("gather1") and m.buy("bag1") and not m.can_buy("wings1"),"two portions of pollen needed")
	check(m.transition_to("pond"),"enter blue flowers")
	earn_material(m)
	check(m.buy("wings1") and m.materials.fiber==0 and m.max_energy()==50,"pollen pays for wings")
	check(m.buy("meadow") and m.transition_to("meadow"),"new wings count toward opening violet")
	m.materials.fiber=4
	m.materials.resin=1
	earn_material(m)
	var coins: int=m.coins
	check(m.buy("wings2") and coins-m.coins==25 and m.max_energy()==70 and m.materials=={"fiber":0,"resin":0},"real feather pays second wings price")
	check(not m.buy("wings2"),"cannot spend twice")

# Exercise real steering, gathering and gate interaction on the generated trip.
func fly_to(field, target: Vector2) -> void:
	for frame in 160:
		if field.p.distance_to(target) <= 8.0: break
		field.step(.05,field.p.direction_to(target),false)
	for frame in 5: field.step(.05,Vector2.ZERO,false)
	check(field.p.distance_to(target) < 25.0 and field.phase=="active","landmark reachable with ordinary flight")

func first_gather(field) -> Array:
	for frame in 80:
		field.step(.05,Vector2.ZERO,true)
		if field.cargo > 0: break
	return field.events.filter(func(e): return e.kind == "nectar_picked").map(func(e): return e.id)

func check_landmark_routes() -> void:
	var first = Field.new()
	first.configure("pond",0,1)
	var expected_pair := [first.flowers[0].p, first.flowers[3].p]
	var middle: Vector2 = first.flowers[0].p.lerp(first.flowers[3].p,.5)
	var jar := Rect2(282.64,379.31,194.51,240.10)
	check(middle.distance_to(jar.end) < 135 and middle.y > jar.end.y,"blue pair grows below the painted jar")
	first.stats.owned.assign(["reach"])
	var clear_distance: float = first.ENTRY_RADIUS + first.stats.harvest_radius() + first.SPEED*.05
	for at: Vector2 in expected_pair:
		check(first.p.distance_to(at)>clear_distance,"blue landmarks leave a full returning step clear of upgraded gather reach")
	var violet = Field.new()
	violet.configure("violet",0,1)
	var near_purple: Vector2 = violet.flowers[0].p
	var entry: Vector2 = violet.p
	check(entry.distance_to(near_purple) > clear_distance and entry.distance_to(near_purple) < 320,"purple first flower just beyond the return gate")
	for seed_value in [1,2,4,8,14,32]:
		for rank in 3:
			first.configure("pond",0,seed_value)
			first.set_supply_rank(rank)
			check([first.flowers[0].p,first.flowers[3].p]==expected_pair and first.flowers[0].stock==1 and first.flowers[3].stock==1,"recognizable pair across seeds and abundance")
			if seed_value != 1 or rank != 0: first.stats.owned.assign(["gather1","twin"])
			fly_to(first,middle)
			var picked := first_gather(first)
			picked.sort()
			if "twin" in first.stats.owned: check(picked==[0,3] and first.cargo==2,"one hold fills both jar flowers before filling a second ring separately")
			else: check(picked.size()==1 and picked[0] in [0,3] and first.cargo==1,"ordinary bee fills one ring at the same spot")
			violet.configure("violet",0,seed_value)
			violet.set_supply_rank(rank)
			check(violet.flowers[0].p==near_purple and violet.flower_guard(0)==null,"unguarded purple entry survives abundance upgrades")
			fly_to(violet,near_purple)
			check(first_gather(violet)==[0] and violet.cargo==1,"first open flower yields one purple nectar")
			fly_to(violet,entry)
			violet.step(.05,Vector2.ZERO,true)
			check(violet.phase=="returned" and violet.cargo==1 and not violet.events.any(func(e): return e.kind=="guard_contact"),"first purple nectar comes home without an attack or rescue")
			check(violet.guards.any(func(g): return violet.materials[g.slot].enabled and g.bird and g.anchor.distance_to(near_purple)>g.notice()),"deeper guarded flowers remain on the slope")
	var next = Field.new()
	next.configure("pond",0,33)
	check(next.flowers[24].p!=first.flowers[24].p,"distant blue flowers still vary by trip")
	next.configure("violet",0,33)
	check(next.flowers[24].p!=violet.flowers[24].p,"distant purple flowers still vary by trip")

func check_old_trip_layouts() -> void:
	for region in ["pond","violet"]:
		var old = Field.new()
		old._configure_trip(region,1,8,false)
		old.set_supply_rank(2)
		old._after_nectar_picked(old.flowers[0])
		var saved: Dictionary = old.snapshot()
		check(not saved.has("landmark_sites"),"legacy field has no landmark marker")
		var resumed = Field.new()
		check(resumed.restore(saved) and resumed.snapshot()==saved and resumed.guards[2].anchor==old.guards[2].anchor,"old in-flight flowers, guard and refill resume exactly")
		var invalid := saved.duplicate(true)
		invalid.landmark_sites = "true"
		check(not resumed.restore(invalid) and resumed.snapshot()==saved,"invalid landmark marker rejected")
		var altered := saved.duplicate(true)
		altered.landmark_sites = true
		check(not resumed.restore(altered) and resumed.snapshot()==saved,"wrong layout marker rejected without changing ongoing trip")
		resumed.configure(region,1,9)
		check(resumed.snapshot().get("landmark_sites",false) and resumed.flowers[0].p!=old.flowers[0].p,"next departure enables landmarks")

func _initialize() -> void:
	check_material_economy()
	check_landmark_routes()
	check_old_trip_layouts()
	for region in ["pond","violet"]:
		for seed_value in range(1,9):
			for rank in 3:
				var field = Field.new()
				field.configure(region,1,seed_value)
				field.set_supply_rank(rank)
				check(field.flowers.filter(func(f): return f.enabled).size() == [16,24,36][rank],"flower abundance "+region)
				check(field.materials.filter(func(m): return m.enabled).size() == [3,4,6][rank],"material abundance "+region)
				for i in field.flowers.size():
					var flower: Dictionary = field.flowers[i]
					check(Layout.walkable(field.layout,flower.p,55),"flower stays on visible ground")
					for j in i: check(flower.p.distance_to(field.flowers[j].p) >= 80,"flower breathing room")
				for guard in field.guards:
					if field.materials[guard.slot].enabled:
						check(field.flowers[guard.flower].enabled and Layout.walkable(field.layout,guard.position(),5),"guard shares reachable enabled flower")
				var copy = Field.new()
				check(copy.restore(field.snapshot()),"population cold restore")
				check(copy.supply_rank == rank and copy.flowers == field.flowers,"no hidden population reset")
				var bad: Dictionary = field.snapshot()
				bad.flowers[2].enabled = not bad.flowers[2].enabled
				check(not copy.restore(bad),"reject illegal enabled slot")
	for rank in 3:
		var f = Field.new()
		f.configure("pond",1,4)
		f.set_supply_rank(rank)
		f._enter_phase(f.flowers[0],"empty",false)
		var seconds: float = [20,14,10][rank]
		for i in int((seconds-.1)/.05): f._supply(.05)
		check(f.flowers[0].phase == "bud","flower still grows before deadline")
		for i in 4: f._supply(.05)
		check(f.flowers[0].phase == "ripe","upgraded flower regenerates on time")
	print("Regional field: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
