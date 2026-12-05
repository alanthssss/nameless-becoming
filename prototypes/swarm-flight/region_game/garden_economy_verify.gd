extends SceneTree
const E = preload("res://region_game/four_gardens_economy.gd")
const A = preload("res://region_game/four_gardens_catalog.gd")
const G = preload("res://region_game/garden_goods.gd")
const C = preload("res://region_game/garden_counter.gd")

class Model:
	extends RefCounted
	var owned: Array=["bag2"]
	var enabled: Array=[]
	var cargo={"blue":0,"rose":0}
	var garden_stock={"forest":0,"hedge":0}
	var garden_materials={"acorn":0,"silk":0}
	var coins:=0
	var sold_total:=0
	var rose_sold:=0
	var field
	var area: String="hub"
	var trip_index:=1
	var p:=Vector2.ZERO
	var v:=Vector2.ZERO
	var proofs: Array=[]
	var campaign_economy=E.new()
	func capacity(): return 16+campaign_economy.extra_capacity(self)
	func cargo_total(): return int(cargo.blue)+int(cargo.rose)+int(garden_stock.forest)+int(garden_stock.hedge)
	func at_home(): return area=="hub"
	func skill_level(id): return A.cell(id).get("ranks",[]).size() if id in enabled else 0
	func earn_garden_proof(id):
		if id not in proofs: proofs.append(id)

class Field:
	extends RefCounted
	var cargo:=0
	var layout := {"nodes":[{"p":Vector2(0,0)},{"p":Vector2(400,20)},{"p":Vector2(800,60)},{"p":Vector2(1200,10)},{"p":Vector2(100,400)}]}
	var flowers := [{"p":Vector2(0,5)},{"p":Vector2(400,100)}]

var checks:=0
var failed:=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL "+label)

func _initialize() -> void:
	var m=Model.new()
	var e=m.campaign_economy
	m.enabled=["relay","post","carry_rail","carry_service_route","trade_itinerary","trade_toast","trade_press","wrap","carry_knot","carry_fold_tray","carry_liner","carry_shellcase","sample","blend","order","counter"]
	m.area="forest"
	m.field=Field.new()
	e.on_depart(m,"forest")
	for i in 8:
		e.on_harvest(m,"forest",e.color_for("forest",i),0,false)
	m.garden_stock.forest=8
	m.field.cargo=8
	check(e.base_value(m)==12,"six blue and two violet forest flowers")
	m.p=e.station_point(m,"forest_rail")
	check(e.perform(m,"post","carry_service_route",1,"use")=="","cannot use remote second station")
	check(e.perform(m,"forest_rail","carry_rail",4,"use")!="" and m.garden_stock.forest==0,"first station transfers all eight from the bag")
	m.p=e.station_point(m,"post")
	check(e.perform(m,"post","carry_service_route",1,"use")!="" and e.goods.quantity(["chain:forest"])==2,"two identifiable shipped portions")
	check(e.perform(m,"post","carry_service_route",1,"use")=="","a chain cannot duplicate the first two portions")
	e.on_return(m,"forest",false)
	m.area="hub"; m.field=null
	check(m.proofs.is_empty() and e.goods.quantity(["home"])==6,"ordinary remainder unloads separately from unsigned delivery")
	check(e.perform(m,"counter","receive_chain",1,"use")!="" and m.proofs==["carry_service_route"] and e.goods.quantity(["home"])==8,"receive chain proof only with delivery")
	check(e.perform(m,"counter","receive_chain",1,"use")=="","second receipt empty")
	check(e.perform(m,"counter","trade_itinerary",1,"pond+forest")!="","guest order specifies distinct origins")
	check(e.perform(m,"counter","trade_itinerary",1,"forest")!="" and e.goods.quantity(["home"])==6 and m.coins==0,"partial order moves real forest goods")
	check(e.perform(m,"counter","trade_itinerary",1,"forest")=="","one garden cannot fill both lines")
	var cold=E.new()
	check(cold.restore(JSON.parse_string(JSON.stringify(e.snapshot()))),"cold restore during split shipment")
	m.campaign_economy=cold; e=cold
	e.goods.add("home","pond","blue","",2,2)
	check(e.perform(m,"counter","trade_itinerary",1,"pond")!="" and m.proofs.has("trade_itinerary") and m.coins==8,"second real origin earns four ordinary and four fee")
	check(e.perform(m,"counter","trade_itinerary",1,"pond")=="","cannot repeat a paid order")
	m.garden_materials.acorn=1
	check(e.perform(m,"counter","trade_toast",1,"process")!="" and m.garden_materials.acorn==0 and e.items.size()==1,"baking moves three forest nectar and one acorn")
	check(e.perform(m,"counter","trade_toast",1,"process")=="" and e.items.size()==1,"no goods minted on insufficient acorns")
	var coin=m.coins
	check(e.perform(m,"counter","product_sale",1,"toast")!="" and m.coins>coin and e.items.is_empty(),"processed sale consumes product")
	check(e.perform(m,"counter","product_sale",1,"toast")=="","cannot sell same product twice")
	check(e.perform(m,"counter","home_sale",1,"use")!="" and e.goods.quantity(["home"])==0,"sell unloaded goods precisely once")
	m.area="pond"; m.field=Field.new(); m.trip_index=3
	e.on_depart(m,"pond")
	for i in 7: e.on_harvest(m,"pond","blue",i,false)
	m.cargo.blue=7; m.field.cargo=7
	m.p=e.station_point(m,"entry"); e.steady=0.1
	check(e.perform(m,"entry","wrap",1,"use")=="","moving too soon cannot seal a pouch")
	e.steady=1
	check(e.perform(m,"entry","wrap",1,"use")!="","seal three before rescue")
	e.before_rescue(m); m.cargo.blue=3
	e.on_return(m,"pond",true)
	check(m.cargo.blue==5,"rescue preserves three sealed plus half of four unprotected")
	var damaged: Dictionary=e.snapshot(); damaged.lots[0].n=-1
	check(not e.restore(damaged) and e.goods.quantity(G.HAND)==5,"reject invalid ledger without mutation")
	m.area="hub";m.field=null
	e.goods.take(G.HAND,99);m.cargo.blue=0
	m.enabled=[]
	for cell in A.data().cells:
		if cell.branch in ["carry","trade"]: m.enabled.append(cell.id)
	var passive:=["bag","pleats","carry_basket_rim","carry_flower_sleeve","carry_knot","meadow","market"]
	for cell in A.data().cells:
		if cell.branch not in ["carry","trade"] or cell.id in passive: continue
		var supported: bool=cell.branch=="trade"
		for ids in E.Freight.STATIONS.values(): supported=supported or cell.id in ids
		check(supported,"each purchased cell has an action: "+str(cell.id))
		for i in cell.ranks.size():
			var choices: Array=e.choices(m,"counter",cell.id,i+1)
			check(not choices.is_empty(),"rank "+str(cell.ranks[i].id))
	verify_real_model()
	verify_colour_orders()
	print("Four Gardens economy: %d checks, %d failures" % [checks,failed])
	quit(1 if failed else 0)


func verify_real_model() -> void:
	var game=preload("res://region_game/model.gd").new()
	game.p=game.HUB_DEPART
	check(game.transition_to("pond"),"normal game enters first field")
	var flower: Dictionary=game.field.flowers[0]
	game.field.p=flower.p
	game.field.v=Vector2.ZERO
	for frame in 60: game.step(.04,Vector2.ZERO,true,false)
	check(game.cargo_total()>0,"ordinary held harvest puts real nectar in the bag")
	check(game.campaign_economy.goods.quantity(G.HAND)==game.cargo_total(),"ordinary model and per-origin ledger agree")
	var restored=game.get_script().new()
	check(restored.restore_payload(JSON.parse_string(JSON.stringify(game.to_payload()))),"full game cold load with harvested batch")
	restored.field.p=restored.field.layout.nodes[0].p
	restored._sync_field()
	check(restored.transition_to("hub"),"return normally after cold load")
	var price: int=restored.cargo_value()
	check(price>0 and restored.sell()==price and restored.cargo_total()==0,"normal shop pays original blue price")
	check(restored.sell()==0,"repeat shop confirmation cannot mint payment")

func verify_colour_orders() -> void:
	var m=Model.new()
	var e=m.campaign_economy
	m.enabled=["order","counter","blend","trade_shortpair","trade_quote","trade_age","trade_toast","trade_sieve","trade_press","trade_tray","trade_series","workshop","trade_layaway"]
	check(e.perform(m,"counter","order",1,"blue")!="","accept next-trip order")
	check(e.perform(m,"counter","counter",1,"blue")!="","write second table separately")
	check(e.perform(m,"counter","blend",1,"use")!="","choose paired recipe")
	m.trip_index+=1
	e.goods.add("hand","pond","blue","",m.trip_index,9)
	e.goods.sync_hand(m)
	var bonus: int=e.on_sell(m,{"blue":9,"rose":0})
	check(bonus==7,"5 and 4 receive distinct main and second table fees")
	check(e.plans.blend.got_blue==0,"orders and pairings cannot count the same honey")
	m.cargo.blue=0
	e.goods.add("home","pond","blue","",m.trip_index,4)
	e.goods.add("home","meadow","rose","",m.trip_index,4)
	var coins_before: int=m.coins
	check(e.perform(m,"counter","home_sale",1,"use")!="" and m.coins==coins_before+24,"four blue and four purple pay ordinary sixteen and eight bonus")
	e.goods.add("home","forest","rose","",m.trip_index,3)
	e.goods.add("home","forest","blue","",m.trip_index,3)
	m.garden_materials.silk=1
	check(e.perform(m,"counter","trade_sieve",2,"process")!="" and m.garden_materials.silk==0,"filter consumes real originating batch and one silk")
	check(e.perform(m,"counter","trade_sieve",1,"process")=="","a second bottle needs more silk")
	e.goods.add("home","pond","blue","",m.trip_index,6)
	check(e.perform(m,"counter","workshop",1,"blue")!="" and e.goods.quantity(["wax_jar"])==2,"wax shop seals two real same-colour portions")
	check(e.perform(m,"counter","workshop",1,"withdraw")!="" and e.goods.quantity(["wax_jar"])==0,"wax jar unseals to original colours")
	check(e.perform(m,"counter","workshop",1,"blue")=="","workshop cannot seal twice in one visit")
