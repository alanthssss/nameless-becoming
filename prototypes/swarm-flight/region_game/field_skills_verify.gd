extends SceneTree
const Field = preload("res://region_game/field.gd")
const Book = preload("res://region_game/four_gardens_catalog.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		push_error(message)
		failures += 1

func trip(ids: Array,area: String="pond",seed_value:=1):
	var f := Field.new()
	f.configure(area,1,seed_value)
	f.stats.owned.assign(ids)
	f.set_supply_rank(0)
	f.energy=f.max_energy()
	return f

func fly(f, at: Vector2) -> void:
	for frame in 300:
		if f.p.distance_to(at) < 4.0: break
		f.step(.025,f.p.direction_to(at)*minf(f.p.distance_to(at)/38.0,1.0),false)
	check(f.p.distance_to(at)<7.0,"flower bay reachable with ordinary movement")

func gather(f, id: int) -> void:
	fly(f,f.flowers[id].p)
	for frame in 100:
		if f.flowers[id].stock == 0: return
		f.step(.025,Vector2.ZERO,true)
	check(false,"flower did not yield nectar")

func _initialize() -> void:
	var f = trip(["gather1","gather2","petal_trace1","garland1"])
	gather(f,6)
	check(f.skills.mark==10,"first hand pick points to nearest stocked flower")
	fly(f,f.flowers[10].p)
	f.step(.025,Vector2.ZERO,true)
	check(f.flowers[10].progress>.25,"marked flower starts at quarter circle")
	var resumed := Field.new()
	check(resumed.restore(f.snapshot()),"field skill state resumes during a chain")
	resumed.stats.owned.assign(f.stats.owned)
	gather(resumed,10)
	gather(resumed,15)
	check(resumed.cargo==4 and resumed.flowers[20].stock==0,"three distinct manual picks pull the fourth real bloom")
	var pair = trip(["reach","beat","reed_flick1","fork1"])
	var g = pair.guards[0]
	var h = pair.guards[2]
	var center: Vector2 = (g.position()+h.position())/2
	fly(pair,center-Vector2(150,0))
	var a: int = g.hp
	var b: int = h.hp
	for n in 15: pair.step(.025,Vector2.ZERO,false,false,true,Vector2.RIGHT)
	check(g.hp==a and h.hp==b,"charging alone does not hit either guard")
	pair.step(.025,Vector2.ZERO,false,false,false,Vector2.RIGHT)
	check(g.hp<a and h.hp<b,"releasing the charged fork damages two distinct live guards")
	check_combat()
	check_flowers()
	check_regional_actions()
	check_feast_proofs()
	check_rescue_history()
	check_all_tiers()
	print("Four Gardens field abilities: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func check_combat() -> void:
	var f=trip(["beat","reach","reed_flick1"])
	var g=f.guards[0]
	var start: Vector2=g.anchor+g.perch+Vector2(-94,0)
	f.p=start
	f.step(.02,Vector2.ZERO,false)
	check(g.state=="warn","perched butterfly actually locks a sweep")
	for i in 16: f.step(.025,Vector2.UP,false)
	for i in 29: f.step(.025,Vector2.ZERO,false)
	check(g.state=="recover" and g.dodged and not g.contacted,"ordinary side flight clears the locked sweep")
	var aim: Vector2=f.p.direction_to(g.position())
	var before: float=f.energy
	f.step(.01,Vector2.ZERO,false,false,true,aim)
	check(is_equal_approx(before-f.energy,1.006),"return stroke refunds one of the two energy on a real dodge")
	check(not g.dodged,"that sweep's refund is consumed once")
	var lone=trip(["beat","reach","reed_flick1","fork1","fork2"])
	var solo=lone.guards[4]
	lone.p=solo.position()-Vector2(72,0)
	for i in 18: lone.step(.025,Vector2.ZERO,false,false,true,Vector2.RIGHT)
	var hp: int=solo.hp
	lone.step(.02,Vector2.ZERO,false,false,false,Vector2.RIGHT)
	check(hp-solo.hp==2,"charged three-target fan cannot hit an isolated target twice")
	var hit=trip(["beat","reach","reed_flick1"])
	var guard=hit.guards[0]
	hit.p=guard.anchor+guard.perch+Vector2(-72,0)
	for i in 46: hit.step(.025,Vector2.ZERO,false)
	check(guard.contacted and not guard.dodged,"standing through a sweep never earns a counter")

func check_flowers() -> void:
	var f=trip(["gather1","gather2","garland1","petal_trace1"])
	f.cargo=f.capacity()-3
	gather(f,6)
	gather(f,10)
	gather(f,15)
	check(f.cargo==f.capacity() and f.flowers[20].stock>0,"no reward or flower depletion when the chain fills the last slot")
	var broken=trip(["gather1","gather2","garland1","petal_trace1"])
	gather(broken,6)
	for frame in 170: broken.step(.025,Vector2.ZERO,false)
	gather(broken,10)
	gather(broken,15)
	check(broken.cargo==3 and broken.flowers[20].stock>0,"expired chain cannot pull a neighbour")
	var all := []
	for cell in Book.data().cells:
		if cell.branch=="gather":
			for r in cell.ranks: all.append(r.id)
	var f2=trip(all)
	f2.skills.read_ranks(f2)
	var near: Dictionary=f2.flowers[6]
	f2.p=near.p
	f2.skills.work_id=near.id
	f2.skills.working_since=0
	f2.elapsed=3
	var faster: float=f2.skills.prepare_bloom(f2,near,[6] as Array[int],.016)
	check(faster>1.29,"actual stationary hand harvest benefits from the bought threshold")
	f2.p+=Vector2(85,0)
	check(f2.skills.prepare_bloom(f2,near,[6] as Array[int],.016)<1.29,"standing far from the flower heart does not get the bonus")
	f2.skills.last_pick=6
	f2.skills.last_pick_at=3
	f2.cargo=1
	check(f2.skill_action("pivot") and f2.skills.pivot_id==6,"active return mark selects the freshly harvested flower")
	var saved: Dictionary=f2.snapshot()
	var resumed:=Field.new()
	check(resumed.restore(saved),"rank-specific mark and per-flower use round trip")
	saved.field_skills.mark=99
	check(not Field.new().restore(saved),"out-of-range saved flower mark is rejected")

func check_regional_actions() -> void:
	var forest=trip(["gather_hollow_1","gather_deep_1","gather_angle_1","gather_fern_1","forage_acorn_1"],"forest")
	forest.skills.read_ranks(forest)
	var flower: Dictionary=forest.flowers[6]
	var out: Vector2=forest.skills.opening(6)
	forest.p=flower.p+out*67
	forest.face=-out
	check(forest.skills.accepts(forest,6,-1),"forest opening gives frontal access to a hollow bloom")
	forest.p=flower.p-out*70
	forest.face=out
	check(not forest.skills.accepts(forest,6,-1) and not forest.clear_line(forest.p,flower.p),"the trunk blocks backwards hollow harvest and wingbeats")
	var ordinary=trip([],"forest")
	ordinary.p=ordinary.flowers[6].p+out*67
	ordinary.face=-out
	check(not ordinary.skills.accepts(ordinary,6,-1),"a fresh forest visit cannot harvest through a locked tree hollow")
	check(forest.guards[0].species=="squirrel" and forest.guards[0].material_kind()=="acorn","forest wardens award acorns")
	var hedge=trip(["forage_silk_1","forage_crossweb_1","gather_seam_1","gather_lee_1"],"hedge")
	hedge.skills.read_ranks(hedge)
	var spider=hedge.guards[0]
	var joint: Vector2=spider.web_joint()
	hedge.p=joint+Vector2(0,-7)
	hedge.face=Vector2.DOWN
	check(hedge.skill_action("forage_silk"),"directional action physically tugs a connected silk")
	check(spider.lured and hedge.guards[2].lured,"a tug at the shared crossing lures both attached spiders")
	check(spider.hp==spider.max_hp() and hedge.material_count==0,"luring does no damage and produces no item")
	var restored:=Field.new()
	check(restored.restore(hedge.snapshot()) and restored.guards[0].lured,"two-spider crossing and active regional journey resume")
	var front: Vector2=hedge.flowers[6].p+hedge.skills.opening(6)*60
	hedge.p=front
	hedge.face=-hedge.skills.opening(6)
	hedge.elapsed=2.1
	check(hedge.skills.accepts(hedge,6,-1),"open hedge seam accepts a frontal manual harvest")
	hedge.elapsed=4.8
	check(not hedge.skills.accepts(hedge,6,-1),"covered hedge seam interrupts gathering")
	var saw:=false
	for f in hedge.flowers:
		if f.enabled and hedge.skills.color_of(hedge,f.id)=="blue": saw=true
	check(saw,"mixed nectar colours survive a real hedge field")

func check_all_tiers() -> void:
	var f=Field.new()
	f.configure("pond",1,1)
	f.stats.owned.clear()
	var visited:=0
	for c in Book.data().cells:
		if c.branch not in ["gather","forage"]: continue
		for i in c.ranks.size():
			f.stats.owned.append(c.ranks[i].id)
			f.skills.read_ranks(f)
			check(f.skills.tier(c.id)==i+1 and f.skills.amount(c.id)>0.0,"active rank and parameter: "+c.ranks[i].id)
			visited+=1
	check(visited==270,"all harvest and foraging ranks bound to their catalog entries")

func check_feast_proofs() -> void:
	var f=trip(["gather1","gather2","twin","reach","bag1","bag2","wings1","wings2","petal_trace1","garland1","cascade1","gather_backline_1"],"pond",3)
	f.set_supply_rank(1)
	fly(f,f.layout.nodes[1].p+Vector2(500,-40))
	for tick in 430:
		f.step(.025,Vector2.LEFT*.32,true)
		if f.events.any(func(e):return e.get("proof","")=="gather_backline"): break
	check(f.events.any(func(e):return e.get("proof","")=="gather_backline"),"flying home around the bend chains real flowers into the return cascade proof")
	var pickups:=0
	for e in f.events:
		if e.kind=="nectar_picked": pickups+=1
	check(f.cargo==pickups and f.cargo>=5,"homeward cascade conserves each credited drop")
	var hunter=trip(["reach","beat","wings1","wings2","reed_flick1","fork1","catch_net1","forage_pairhunt_1"],"pond",3)
	var first=hunter.guards[0]
	var second=hunter.guards[2]
	fly(hunter,first.anchor+Vector2(-125,-57))
	for tick in 130:
		hunter.step(.025,Vector2.ZERO,false,false,tick%24==0,hunter.p.direction_to(first.position()))
		if first.hp==0: break
	check(first.hp==0 and hunter.skills.pursuit==second.slot and not hunter.skills.results.get("pairhunt",false),"first cleared site marks the other warden without an automatic second hit")
	for tick in 16: hunter.step(.025,Vector2.DOWN*.8,false)
	for tick in 25:
		hunter.step(.025,Vector2.ZERO,false,false,tick%6==0,hunter.p.direction_to(second.position()))
		if hunter.skills.results.get("pairhunt",false): break
	check(hunter.skills.results.get("pairhunt",false) and hunter.material_count>0,"turning and striking the marked second site records the return-with-material task")

func check_rescue_history() -> void:
	var m=preload("res://region_game/model.gd").new()
	m.field_history={"last_region":"forest","last_manual":4,"last_defeated":2,"last_counter":true}
	m.p=m.HUB_DEPART
	check(m.transition_to("pond"),"depart with a previous trip in the journal")
	m.field.p=m.field.flowers[0].p
	m._sync_field()
	for frame in 65:
		m.step(.05,Vector2.ZERO,true,false)
		if m.cargo.blue>0: break
	check(m.field.skills.results.manual==1,"one hand-pick occurred on the rescue trip")
	m.field.energy=.001
	m.step(.025,Vector2.ZERO,false,false)
	check(m.at_home() and m.field_history.last_region=="pond" and m.field_history.last_manual==1 and m.field_history.last_defeated==0 and not m.field_history.last_counter,"a rescue replaces the previous trip's region and counters")
	check(m.garden_proofs.is_empty() and m.returned_nectar.pond==0,"a rescue gives no normal-return credit")
