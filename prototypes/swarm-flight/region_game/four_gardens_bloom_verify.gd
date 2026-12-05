extends SceneTree
const Model=preload("res://region_game/model.gd")
const Bloom=preload("res://region_game/four_gardens_bloom.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize() -> void:
	var m=Model.new()
	m.owned.assign(["gather1","gather2","reach","bag1","meadow","twin","reserve","supply1","supply2",
		"pollen1","pollen2","bud1","ripple1","bloom_plot_1","bloom_carrypollen_1","bloom_sluice_1","bloom_seedcross_1","bloom_relay_1"])
	m.completed=true
	check(m.transition_to("pond"),"depart from the courtyard")
	var b=m.garden_practice.bloom
	var field=m.field
	check(b.perform(m,"bloom/bloom_plot/sow/0").contains("已完成"),"plant a real next-trip nursery on the entry map")
	field.departed=true
	check(m.transition_to("hub"),"return before the seedling is available")
	check(m.transition_to("pond"),"revisit the same shoreline")
	field=m.field
	var markers:Array=b.markers(m).filter(func(item):return item.has("flower"))
	check(markers.size()==1,"one paid seedling grows in its selected bed")
	if not markers.is_empty():
		field.p=markers[0].p
		for f in field.flowers:
			if f.enabled:field._enter_phase(f,"empty",false)
		for i in 70:m.step(.05,Vector2.ZERO,true,false)
		check(not b.trip.seedlings[0].filled and m.cargo.blue==1 and field.cargo==1,"hold the normal gather key to bring the one grown flower into the real basket")
		check(m.campaign_economy.goods.quantity(["hand"],{"area":"pond"})==1,"nursery nectar retains origin in the actual sale ledger")
	var active:Array=[]
	for f in field.flowers:
		if f.enabled:active.append(f.id)
	var id:int=active[0]
	var f:Dictionary=field.flowers[id]
	field.p=f.p
	field._enter_phase(f,"ripe",false)
	field.empty_harvested_flower(f)
	var wait:float=f.nectar_wait
	var selected:String=b.perform(m,"bloom/pollen/leave")
	check(selected.contains("1 株") and f.nectar_wait==wait-5,"pollen II advances an actual empty flower by five seconds")
	b.perform(m,"bloom/pollen/leave")
	check(f.nectar_wait==wait-5,"the same empty period cannot receive pollen twice")
	var second:Dictionary=field.flowers[active[1]]
	field.p=second.p
	field._enter_phase(second,"bud",false)
	b.perform(m,"bloom/bud/open")
	check(is_equal_approx(second.phase_time,second.phase_duration*.22),"protecting a bud advances its own opening phase")
	var snapshot:Dictionary=b.snapshot()
	var copy=Bloom.new()
	check(copy.restore(JSON.parse_string(JSON.stringify(snapshot))) and copy.relay_index==b.relay_index and copy.trip.seedlings.size()==1,"restore the exact trip, planted flower and cross-garden book")
	check(not copy.restore({"relay":[]}),"reject an incomplete garden state")
	check(m.cargo.blue==1,"tending and inspecting never pays a second serving of nursery honey")
	_relay_validation()
	print("Four Gardens flower husbandry: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func _return(m) -> void:
	m.field.p=m.field.layout.nodes[0].p
	m.field.departed=true
	check(m.transition_to("hub"),"safe return through the garden entry")

func _explore(m,destination:String) -> void:
	check(m.transition_to(destination),"depart to "+destination)
	m.field.p=m.field.layout.nodes[1].p
	m.step(.05,Vector2.ZERO,false,false)
	_return(m)

func _relay_validation() -> void:
	var m=Model.new()
	m.completed=true
	m.owned.assign(["gather1","gather2","bag1","reach","twin","reserve","meadow","supply1","supply2","pollen1","bloom_relay_1","banquet_board"])
	var b=m.garden_practice.bloom
	_explore(m,"pond")
	_explore(m,"meadow")
	check(b.perform(m,"bloom/bloom_relay/write/pond/0").contains("已完成"),"write the first actually observed bed")
	check(b.perform(m,"bloom/bloom_relay/write/meadow/0").contains("已完成"),"append a distinct region")
	m.transition_to("pond")
	var first:int=b.beds[0][0]
	var f:Dictionary=m.field.flowers[first]
	m.field.p=f.p
	m.field._enter_phase(f,"ripe",false)
	m.field.empty_harvested_flower(f)
	b.perform(m,"bloom/pollen/leave")
	check(b.relay_index==1,"only hands-on pollen at the prescribed first bed starts the relay")
	_return(m)
	m.transition_to("meadow")
	m.field.p=m.field.layout.nodes[1].p
	var target:int=b.beds[0][0]
	f=m.field.flowers[target]
	m.field._enter_phase(f,"ripe",false)
	m.field.empty_harvested_flower(f)
	f.nectar_wait=3.0
	b.perform(m,"bloom/bloom_relay/relay/0")
	check(f.stock==1 and not b.relay_ready,"touching the second board brings real nectar forward without stamping the proof")
	b.harvest(m,target,true)
	check(not b.relay_ready,"automatically collected neighbouring nectar cannot stand in for the final manual pickup")
	m.field.p=f.p
	m.field._locked.assign([target])
	for i in 45:m.step(.05,Vector2.ZERO,true,false)
	check(b.relay_ready and m.cargo.rose>0,"ordinary harvesting gathers the newly ripened nectar")
	_return(m)
	check(m.garden_proofs==["bloom_relay"],"a real cross-garden return earns the matching specialization seal once")
	var snapshot:Dictionary=b.snapshot()
	var corrupt:=snapshot.duplicate(true)
	corrupt.relay[0].bed=99
	check(not Bloom.new().restore(corrupt),"out-of-range persisted bed is rejected")
