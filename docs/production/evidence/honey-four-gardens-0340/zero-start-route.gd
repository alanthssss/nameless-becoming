extends SceneTree
const Model=preload("res://region_game/model.gd")
const A=preload("res://region_game/four_gardens_catalog.gd")
const Geo=preload("res://region_greybox/layout.gd")
var m=Model.new()
var purchase_log: Array=[]
var expedition_log: Array=[]
var step_no:=0
var proof_log:Array=[]
var return_check:=false
var ledger_ok:=true
var stuck:=""
var milestone: Dictionary={}
# Optional output path, supplied after -- as --qa-report=/absolute/path.json.
var report_path := ""
var totals: Array=[0,0,0,0,0]
var income: Array=[0,0,0,0,0]

func position_bee(at: Vector2) -> void:
	m.field.p=at
	m.field.v=Vector2.ZERO
	m._sync_field()

func forage(at_most: int) -> void:
	var f=m.field
	for g in f.guards:
		if m.at_home() or f.phase!="active" or f.energy<8 or f.material_count>=at_most: break
		if not f.materials[g.slot].enabled or g.hp<1:continue
		var material_start: int=f.material_count
		for frame in 110:
			if m.at_home() or f.phase!="active" or f.energy<4 or f.material_count>material_start:break
			var target: Vector2=g.position()
			var spot:=Vector2.ZERO
			for axis: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP]:
				var p:=target+axis*51
				if Geo.walkable(f.layout,p,16) and f.clear_line(p,target) and not f.flight_blocked(p,p,16):
					spot=p
					break
			if spot.is_zero_approx():break
			position_bee(spot)
			var attack:=frame%13==0
			m.step(.05,Vector2.ZERO,false,false,attack,spot.direction_to(target))

func gather() -> void:
	var f=m.field
	for flower in f.flowers:
		if m.at_home() or f.phase!="active" or f.energy<4 or f.cargo>=m.capacity():break
		if not flower.enabled or flower.stock<=0 or f.guard_blocks(flower.id):continue
		if flower.p.distance_to(f.layout.nodes[0].p)<165 or f.flight_blocked(flower.p,flower.p,16) or not Geo.walkable(f.layout,flower.p,16):continue
		position_bee(flower.p)
		var before: int=f.cargo
		for frame in 45:
			if m.at_home() or f.phase!="active" or f.energy<3 or f.cargo>before:break
			m.step(.1,Vector2.ZERO,true,false)
		if f.cargo==before and f.phase!="active":break

func expedition(area: String,need_mat:int) -> bool:
	var before_wallet: Array=m.growth_wallet()
	m.p=m.HUB_DEPART
	if not m.transition_to(area): stuck="depart "+area;return false
	if need_mat>0:forage(mini(need_mat,3))
	if not m.at_home():gather()
	if m.at_home() or m.field.phase!="active":stuck="unexpected rescue "+area;return false
	var e=m.campaign_economy
	if area=="forest" and m.skill_level("carry_service_route")>0 and "carry_service_route" not in m.garden_proofs:
		position_bee(e.station_point(m,"forest_rail"))
		var one: String=e.perform(m,"forest_rail","carry_rail",1,"use")
		position_bee(e.station_point(m,"post"))
		var two: String=e.perform(m,"post","carry_service_route",1,"use")
		proof_log.append({"trip":m.trip_index,"source":one,"post":two})
	position_bee(m.field.layout.nodes[0].p)
	if not m.transition_to("hub"):stuck="cannot physically return "+area;return false
	var held:=m.cargo_total()
	m.p=m.HUB_SHOP
	if area=="forest" and m.skill_level("carry_service_route")>0 and "carry_service_route" not in m.garden_proofs:
		var received: String=e.perform(m,"counter","receive_chain",1,"use")
		if received!="":proof_log.append({"trip":m.trip_index,"received":received,"proofs":m.garden_proofs.duplicate()})
	if area in ["pond","meadow"] and e.plans.has("trade_itinerary") and "trade_itinerary" not in m.garden_proofs:
		var sale: String=e.perform(m,"counter","trade_itinerary",1,area)
		if sale!="":proof_log.append({"trip":m.trip_index,"origin":area,"order":sale,"proofs":m.garden_proofs.duplicate()})
	var payout:=m.sell()
	var after: Array=m.growth_wallet()
	var gain: Array=[]
	for i in before_wallet.size():
		gain.append(after[i]-before_wallet[i])
		income[i]+=gain[i]
	expedition_log.append({"trip":m.trip_index,"area":area,"nectar":held,"sold":payout,"gain":gain,"wallet":after})
	return true

func needed_id() -> String:
	for id in ["gather1","bag1","gather2","meadow","reach","twin","reserve","market","wings1","beat","petal_trace1","garland1","pleats1","relay1","bag2"]:
		if id not in m.owned:return id
	if "banquet_board" in m.owned:
		for id in ["bag1","pleats1","relay1","carry_rail_1","post1","carry_lift_1","carry_repack_1","carry_window_1","caravan1","carry_service_route_1","meadow","market","order1","trade_layaway_1","trade_stamp_1","trade_hedgestamp_1","blend1","trade_shortpair_1","trade_pairlot_1","trade_series_1","counter1","feastplate1","trade_itinerary_1"]:
			if id not in m.owned:return id
	for gate in ["forest_gate","hedge_gate","banquet_board","feast"]:
		if gate in m.owned:continue
		if m.owned.size()>=int(A.cell(gate).stamps):
			return gate
		var list: Array=[]
		for n in A.data().cells:
			for r in n.ranks:
				if r.id=="start" or n.id in ["workshop","feast","forest_gate","hedge_gate","banquet_board"] or r.id in m.owned:continue
				if not m._missing_prerequisite(r).is_empty():continue
				var available:=true
				for cond in m.rank_world_conditions(r.id):
					if not cond.met:available=false
				if available:
					list.append({"id":r.id,"score":int(r.price[0])+2*int(r.price[1])+2*int(r.price[2])+3*int(r.price[3])+3*int(r.price[4])})
		list.sort_custom(func(a,b):return a.score<b.score if a.score!=b.score else a.id<b.id)
		if not list.is_empty():return list[0].id
	return ""

func action() -> bool:
	if "reserve" in m.owned and not m.completed:
		m.p=m.HUB_RESERVE
		if not m.seal_jar():stuck="seal failed";return false
		milestone.jar=m.trip_index
		print("QA jar trip ",m.trip_index," wallet ",m.growth_wallet())
	if m.signatures_learned()>=2 and not m.garden_lit:
		m.p=m.HUB_LAMP
		if not m.light_path():stuck="lamp failed";return false
	if "feast" in m.owned:
		m.p=m.HUB_BELL
		if not m.ring_bell():stuck="bell failed";return false
		milestone.bell=m.trip_index
		return true
	if "banquet_board" in m.owned and "carry_service_route_1" in m.owned and "carry_service_route" not in m.garden_proofs:
		return expedition("forest",0)
	if "banquet_board" in m.owned and "trade_itinerary_1" in m.owned and "trade_itinerary" not in m.garden_proofs:
		m.p=m.HUB_SHOP
		var e=m.campaign_economy
		if not e.plans.has("trade_itinerary"):
			var opened: String=e.perform(m,"counter","trade_itinerary",1,"pond+meadow")
			if opened=="":stuck="cannot open two-source order";return false
			proof_log.append({"trip":m.trip_index,"order_open":opened})
		var source_area: String="meadow" if e.goods.quantity(["trade_itinerary"],{"area":"pond"})>=2 else "pond"
		return expedition(source_area,0)
	var id:=needed_id()
	if id=="":stuck="no candidate to buy";return false
	var rank:=A.rank(id)
	m.p=m.HUB_TREE
	var before: Array=m.growth_wallet()
	if m.buy(id):
		var d: Array=m.growth_wallet()
		var real_paid: Array=[]
		for i in totals.size():
			real_paid.append(before[i]-d[i])
			totals[i]+=before[i]-d[i]
			if real_paid[i]!=int(rank.price[i]):ledger_ok=false
		purchase_log.append({"trip":m.trip_index,"id":id,"spent":real_paid,"quoted":rank.price,"wallet":d})
		if id in ["forest_gate","hedge_gate","banquet_board","feast"]:
			milestone[id]=m.trip_index
			print("QA ",id," trip ",m.trip_index," buys ",m.owned.size()," wallet ",d)
		return true
	var locations:=["","pond","meadow","forest","hedge"]
	var wallet: Array=m.growth_wallet()
	var area:= "meadow" if "meadow" in m.owned else "pond"
	var need:=0
	for i in range(1,5):
		if wallet[i]<rank.price[i]:
			area=locations[i]
			need=int(rank.price[i])-int(wallet[i])
			break
	if id in ["reserve","market"] and m.rose_sold<6:area="meadow"
	if id=="hedge_gate" and m.returned_nectar.forest<4 and m.returned_acorns<2:area="forest";need=maxi(2,need)
	if id=="banquet_board":
		for region in m.AREAS:
			if m.returned_nectar[region]<1:area=region;break
	if expedition_log.size()>300:stuck="visit cap, need "+id+" "+m.locked_reason(id);return false
	if m.trip_index%15==0:print("QA trip ",m.trip_index," next ",id," ",m.locked_reason(id)," area ",area)
	var gained:=expedition(area,need)
	if gained and expedition_log.size()>=5 and need>0:
		var dry:=true
		var index:=locations.find(area)
		for trip in expedition_log.slice(-5):
			if trip.area!=area or trip.gain[index]>0:dry=false
		if dry:stuck="No material in five visits to "+area+", next "+id;return false
	return gained

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-report="): report_path=arg.trim_prefix("--qa-report=")
	var start:=Time.get_ticks_msec()
	for i in 600:
		step_no=i
		if m.feast_rung:break
		if not action():break
	var restored=Model.new()
	return_check=restored.restore_payload(JSON.parse_string(JSON.stringify(m.to_payload()))) and restored.feast_rung==m.feast_rung and restored.garden_proofs==m.garden_proofs
	var balanced:=true
	for i in 5:
		if income[i]-totals[i]!=m.growth_wallet()[i]:balanced=false
	var result:={"ok":m.feast_rung and return_check and ledger_ok and balanced,"balanced":balanced,"checked_actual_debits":ledger_ok,"cold_load":return_check,"proofs":proof_log,"stuck":stuck,"total_spent":totals,"earned":income,"wallet":m.growth_wallet(),"milestones":milestone,"trips":expedition_log,"purchases":purchase_log,"elapsed_seconds":(Time.get_ticks_msec()-start)/1000.0}
	if not report_path.is_empty():
		var file:=FileAccess.open(report_path,FileAccess.WRITE)
		if file==null:
			quit(1)
			return
		file.store_string(JSON.stringify(result,"\t"))
		file.close()
	print("QA result ",result.ok," issue ",stuck," trips ",m.trip_index," earned ",income," spent ",totals," milestones ",milestone," elapsed ",result.elapsed_seconds)
	quit(0 if result.ok else 1)
