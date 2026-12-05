extends SceneTree
const Model = preload("res://region_game/model.gd")
var failures:=0
var checks:=0

func check(ok: bool,what: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL "+what)

func learn_available(m) -> void:
	var moved := true
	while moved:
		moved=false
		for d in m.upgrade_defs():
			if d.id=="reserve" or not m.can_buy(d.id): continue
			var wallet: Array=m.growth_wallet()
			check(m.buy(d.id),"learn "+d.id)
			var price: Array=m.Catalog.rank(d.id).price
			for i in 5: check(m.growth_wallet()[i]==wallet[i]-int(price[i]),"price %s/%d"%[d.id,i])
			moved=true

func cold(m) -> bool:
	var next:=Model.new()
	return next.restore_payload(JSON.parse_string(JSON.stringify(m.to_payload())))

func visit_and_collect(m,where:String,n:int) -> void:
	m.p=m.HUB_DEPART
	check(m.transition_to(where),"depart for "+where)
	if m.area!=where:return
	# Exercise the real harvest and source ledger away from the entrance.
	var units:=0
	for f in m.field.flowers:
		if units>=n:break
		if not f.enabled or m.field.flower_guard(f.id)!=null:continue
		f.phase="ripe"
		f.phase_duration=18.0
		f.phase_time=0.0
		f.stock=1
		f.erase("nectar_wait")
		m.field.p=f.p
		m._sync_field()
		var pre:int=m.field.cargo
		for i in 50:
			m.step(.05,Vector2.ZERO,true,false)
			if m.field==null:break
			if m.field.cargo>pre:break
		if m.field==null:break
		units+=m.field.cargo-pre
	if m.field==null:return
	check(units>=n,"hand collect %d origin honey in %s"%[n,where])
	check(cold(m),"reload "+where+" in the field")
	m.field.p=m.field.layout.nodes[0].p
	m._sync_field()
	check(m.transition_to("hub"),"return "+where)
	check(m.returned_nectar[where]>=n,"record actual origin on normal arrival "+where)
	m.sell()

func _initialize() -> void:
	var original:=Model.new()
	var old:Dictionary=original.to_payload()
	old.version=3
	old.erase("campaign")
	old.profile.cargo={"blue":2,"rose":0}
	check(original.restore_payload(old),"load original basket")
	check(original.campaign_economy.goods.quantity(["hand"],{"area":"pond","colour":"blue"})==2,"shop counts old honey before the first new departure")
	var m=Model.new()
	m.coins=500000
	m.materials={"fiber":50000,"resin":50000}
	m.garden_materials={"acorn":50000,"silk":50000}
	check(m.upgrade_defs().size()==776 and not m.can_buy("start"),"free root plus 776 unique prices")
	check(not m.can_buy("petal_trace1") and not m.can_buy("forest_gate"),"new profile cannot bypass first jar")
	learn_available(m)
	visit_and_collect(m,"pond",1)
	visit_and_collect(m,"meadow",6)
	learn_available(m)
	check(m.buy("reserve") and not m.can_buy("petal_trace1"),"payment alone does not open chapter two")
	m.p=m.HUB_RESERVE
	check(m.seal_jar(),"seal first jar")
	learn_available(m)
	check(m.signatures_learned()==6 and not m.can_buy("forest_gate"),"signatures need a real courtyard lamp")
	m.p=m.HUB_LAMP
	check(m.light_path() and not m.light_path(),"light once in courtyard")
	learn_available(m)
	check("forest_gate" in m.owned and not m.can_buy("hedge_gate"),"bridge opens the forest")
	visit_and_collect(m,"forest",4)
	learn_available(m)
	check("hedge_gate" in m.owned and not m.can_buy("banquet_board"),"hedge opens before banquet")
	visit_and_collect(m,"hedge",1)
	learn_available(m)
	check("banquet_board" in m.owned and m.garden_proofs.is_empty() and not m.can_buy("feast"),"buying all branches alone cannot open the feast")
	# Cross-component signature settlement is exercised independently by the field, bloom and freight suites.
	for cell in ["flight_ringreturn","carry_service_route","flight_ringreturn"]: m.earn_garden_proof(cell)
	check(m.garden_proofs.size()==2 and m.can_buy("feast"),"two distinct signatures")
	var wallet: Array=m.growth_wallet()
	check(m.buy("feast") and not m.buy("feast") and m.coins==wallet[0]-180,"pay for banquet once")
	check(m.owned.size()==776,"all 776 paid ranks are reachable (%d)"%m.owned.size())
	check(not m.ring_bell(),"cannot ring remotely")
	m.p=m.HUB_BELL
	check(m.ring_bell() and not m.ring_bell() and cold(m),"ring once then reload")
	var invalid: Dictionary=m.to_payload()
	invalid.campaign.proofs=[]
	check(not m.restore_payload(invalid) and m.feast_rung,"reject forged ending transactionally")
	invalid=m.to_payload()
	invalid.campaign.history.samples={"forest":[[0,99]]}
	check(not m.restore_payload(invalid) and m.feast_rung,"reject invalid remembered flower pairs")
	invalid=m.to_payload()
	invalid.campaign.economy.lots.append({"pool":"hand","area":"forest","colour":"blue","lane":"","trip":1,"n":2})
	check(not m.restore_payload(invalid) and m.feast_rung,"reject unbacked basket lots")
	print("Four gardens campaign: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
