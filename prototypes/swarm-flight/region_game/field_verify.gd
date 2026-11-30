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
	check(model.materials[kind]==before and field.materials[2].dropped,"win releases physical reward")
	for i in 8: model.step(.05,Vector2.ZERO,false,false)
	field.p=field.materials[2].p
	model.step(.05,Vector2.ZERO,false,false)
	check(model.materials[kind]==before+1,"regional pickup credits once")
	field.p=field.layout.nodes[0].p
	check(model.transition_to("hub"),"return with the reward")

func check_material_economy() -> void:
	var m=RegionModel.new()
	m.coins=100
	m.materials.fiber=1
	check(m.buy("gather1") and m.buy("bag1") and not m.can_buy("wings1"),"second scale needed")
	check(m.transition_to("pond"),"enter blue flowers")
	earn_material(m)
	check(m.buy("wings1") and m.materials.fiber==0 and m.max_energy()==50,"scales pay for wings")
	check(m.buy("meadow") and m.transition_to("meadow"),"new wings count toward opening violet")
	m.materials.fiber=4
	m.materials.resin=1
	earn_material(m)
	var coins: int=m.coins
	check(m.buy("wings2") and coins-m.coins==25 and m.max_energy()==70 and m.materials=={"fiber":0,"resin":0},"real feather pays second wings price")
	check(not m.buy("wings2"),"cannot spend twice")

func _initialize() -> void:
	check_material_economy()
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
