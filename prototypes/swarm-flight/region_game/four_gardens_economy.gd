extends RefCounted
const Atlas = preload("res://region_game/four_gardens_catalog.gd")
const G = preload("res://region_game/garden_goods.gd")
const Freight = preload("res://region_game/garden_freight.gd")
const Counter = preload("res://region_game/garden_counter.gd")
const STATION_NAMES := {"field":"封装小包","entry":"入口托盘架","first":"岸边寄篮","second":"第二岸台","post":"花园驿点","forest_rail":"树洞滑道","forest_lift":"枝叉绞盘","hedge_window":"篱窗近侧","hedge_far":"篱窗远侧","hook":"枝下挂点","counter":"庭院交割桌"}
const STATION_AT := {"entry":[0,65,32],"first":[1,-30,38],"second":[2,14,24],"post":[3,-65,42],"forest_rail":[2,60,-85],"forest_lift":[4,-36,42],"hedge_window":[2,-40,45],"hedge_far":[4,18,48]}
const RETURNED := ["first","waterproof","second","hard","rail","raised","window","silk","hook","spare","latch","deferred"]
var goods = G.new()
var trip := {}
var settings := {}
var plans := {}
var items: Array = []
var samples: Array = []
var returns := 0
var visitors: Array = []
var steady := 0.0
var last_rescued := false
var receipt := ""

static func color_for(area: String, flower_id: int) -> String:
	if area=="pond": return "blue"
	if area=="meadow" or area=="violet": return "rose"
	if area=="forest": return "blue" if posmod(flower_id,8)<6 else "rose"
	return "blue" if posmod(flower_id,8)<2 else "rose"

func base_value(model) -> int:
	# Old saves have no batch ledger. Their legacy stock has an unambiguous colour.
	var n:=int(model.cargo.blue)+3*int(model.cargo.rose)
	for area in ["forest","hedge"]:
		var total:=int(model.garden_stock.get(area,0))
		var purple:=mini(total,goods.quantity(G.HAND,{"area":area,"colour":"rose"}))
		n+=total+2*purple
	return n

func extra_capacity(model) -> int:
	var n:=Freight.value(model,"pleats")
	n+=int(trip.get("carry_fold_tray",0))
	# Occupied restricted pockets stay valid while the next target is examined.
	return n+goods.quantity(["sleeve","lining"])

func harvest_allowance(model,colour: String,is_twin: bool) -> int:
	var n:=maxi(0,Freight.value(model,"carry_flower_sleeve")-goods.quantity(["sleeve"])) if is_twin else 0
	var selected: Dictionary=settings.get("carry_lining",{})
	if not selected.is_empty() and selected.colour==colour:
		n+=maxi(0,int(selected.n)-goods.quantity(["lining"]))
	return n

func on_harvest(model, area: String, colour: String, flower_id: int, is_twin: bool=false) -> void:
	if area not in G.AREAS: return
	if colour not in ["blue","rose"]: colour=color_for(area,flower_id)
	var norm:= (16 if "bag2" in model.owned else 10 if "bag1" in model.owned else 6)+Freight.value(model,"pleats")
	var pool: String="hand"
	if goods.quantity(["hand","sealed"])>=norm:
		if goods.quantity(["tray","tray_sealed"])<int(trip.get("carry_fold_tray",0)): pool="tray"
		elif is_twin and goods.quantity(["sleeve"])<Freight.value(model,"carry_flower_sleeve"): pool="sleeve"
		elif harvest_allowance(model,colour,false)>0: pool="lining"
	var lane: String=""
	if area=="hedge" and model.field!=null and flower_id>=0 and flower_id<model.field.flowers.size():
		var flower: Dictionary=model.field.flowers[flower_id]
		var middle: Vector2=model.field.layout.nodes[2].p
		lane="inner" if flower.p.y < middle.y else "outer"
	goods.add(pool,area,colour,lane,model.trip_index,1)
	trip.harvested=int(trip.get("harvested",0))+1

func current_trip_return(model,area: String) -> int:
	var sources: Array=G.HAND+RETURNED+["sent:"+area,"chain:"+area]
	return goods.quantity(sources,{"area":area,"trip":model.trip_index})

func tick(model,dt: float) -> void:
	steady=minf(2.0,steady+dt) if model.v.length()<12.0 else 0.0

func on_depart(model, _area: String) -> void:
	goods.adopt_legacy(model)
	trip={}
	steady=0.0

func before_rescue(model) -> void:
	goods.adopt_legacy(model)
	trip.before_rescue=true

func on_return(model, _area: String, rescued: bool) -> void:
	if not rescued: goods.adopt_legacy(model)
	last_rescued=rescued
	if rescued and trip.get("before_rescue",false):
		goods.rescues[str(model.trip_index)]=true
		for colour in ["blue","rose"]:
			var f: Dictionary={"colour":colour}
			var sources:=["hand","lining","sleeve"]
			var raw:=goods.quantity(sources,f)
			goods.take(sources,raw-floori(raw*.5),f)
		goods.take(["tray"],999999)
		goods.move(["hard","waterproof"],"home",999999)
		goods.take(RETURNED,999999)
	else: goods.move(RETURNED,"home",999999)
	goods.move(["tray","tray_sealed","sleeve","lining"],"home",999999)
	goods.move(["sealed"],"hand",999999)
	if not rescued and int(trip.get("harvested",0))>0:
		returns+=1
		var request: Dictionary=settings.get("carry_quick_table",{})
		if not request.is_empty():
			goods.move(G.COUNTER,"banquet",request.n,{"colour":request.colour,"trip":model.trip_index})
	# Ordinary mail unloads at home. Late double-depot deliveries are collected by
	# their owner at the counter; the batch is still physically present meanwhile.
	if model.skill_level("carry_team_tag")==0:
		for area in G.AREAS: goods.move(["sent:"+area],"home",999999)
	goods.sync_hand(model)
	steady=0.0

func on_sell(model, _delivered: Dictionary) -> int:
	goods.adopt_legacy(model)
	var home: Array=goods.take(["home"],999999)
	var hand: Array=goods.take(G.HAND,999999)
	var batch: Array=hand+home
	var market: bool="market" in model.owned
	var bonus:=G.ordinary(batch,market)-G.ordinary(hand,market)
	for lot in home:
		model.sold_total+=int(lot.n)
		if lot.colour=="rose": model.rose_sold+=int(lot.n)
	if not last_rescued:
		bonus+=_sale_orders(model,batch)
	return bonus

func _sale_orders(model,batch: Array) -> int:
	var available: Dictionary={"blue":0,"rose":0}
	for lot in batch:
		if not goods.rescues.has(str(int(lot.trip))): available[lot.colour]+=int(lot.n)
	var bonus:=0
	var tasks:=["order","counter"]
	var prio: String=settings.get("sale_priority","primary")
	if prio=="secondary": tasks.reverse()
	elif prio=="fewest" or prio=="highest":
		tasks.sort_custom(func(a,b):
			var aa: Dictionary=plans.get(a,{})
			var bb: Dictionary=plans.get(b,{})
			return int(aa.get("n",99999)) < int(bb.get("n",99999)) if prio=="fewest" else int(aa.get("fee",0))>int(bb.get("fee",0)))
	for id in tasks:
		var t: Dictionary=plans.get(id,{})
		if t.is_empty() or int(t.trip)!=model.trip_index: continue
		if available[t.colour]>=t.n and (id!="counter" or not plans.has("order") or prio!="primary"):
			available[t.colour]-=t.n
			bonus+=int(t.fee)
			plans.erase(id)
	var ordered:=samples.duplicate()
	if settings.get("first_sample","first")=="last": ordered.reverse()
	for sample in ordered:
		if sample.trip>model.trip_index: continue
		if sample.trip==model.trip_index:
			var other: String="blue" if sample.colour=="rose" else "rose"
			if available[other]>=4:
				available[other]-=4
				bonus+=int(sample.fee)
				samples.erase(sample)
		else: samples.erase(sample)
	for mode in Counter.SALE_MODES:
		var plan: Dictionary=plans.get(mode,{})
		if plan.is_empty(): continue
		for colour in available:
			plan["got_"+colour]=int(plan["got_"+colour])+int(available[colour])
		if plan.got_blue>=plan.blue and plan.got_rose>=plan.rose and plan.get("last",-1)!=model.trip_index:
			plan.got_blue-=plan.blue
			plan.got_rose-=plan.rose
			plan.last=model.trip_index
			bonus+=int(plan.fee)
	return bonus

func on_feast(_model) -> void:
	visitors.clear()
	for item in items.duplicate():
		if item.place!="trade_buffet": continue
		for rule in ["trade_preorder","trade_host"]:
			if item.kind in settings.get(rule,[]) and item.kind not in visitors: visitors.append(item.kind)
		items.erase(item)
	goods.take(["banquet","chest"],999999)

func station_point(model,id: String) -> Vector2:
	if model.field==null: return Vector2.ZERO
	var nodes: Array=model.field.layout.nodes
	var dest: Array=STATION_AT.get(id,[1,0,0])
	if id=="hook": dest=[{"near":1,"bend":2,"far":3}.get(settings.get("hook","near"),1),48,62]
	return Vector2(nodes[dest[0]].p)+Vector2(dest[1],dest[2])

func stations(model) -> Array:
	var out := []
	if model.at_home() or model.field==null: return out
	for id in Freight.STATIONS:
		if id in ["field","counter"] or id.begins_with("forest_") and model.area!="forest" or id.begins_with("hedge_") and model.area!="hedge": continue
		if id=="hook" and not settings.has("hook"): continue
		var active: bool=id=="post" and goods.quantity(["forward:"+str(model.area)])>0
		for skill in Freight.STATIONS[id]:
			if model.skill_level(skill)>0 and (skill!="wrap" or id=="entry"): active=true
		if active: out.append({"id":id,"name":STATION_NAMES[id],"p":station_point(model,id)})
	return out

func near_station(model) -> String:
	var best: String=""
	var best_d:=72.0
	for station in stations(model):
		var dist: float=model.p.distance_to(station.p)
		if dist<best_d:
			best_d=dist
			best=station.id
	return "field" if best.is_empty() and not model.at_home() and model.skill_level("wrap")>0 else best

func options(model,station: String) -> Array:
	var result: Array=[]
	if station!="counter" and station!=near_station(model): return result
	if station=="counter" and not model.at_home(): return result
	for id in Freight.STATIONS.get(station,[]):
		if model.skill_level(id)>0: result.append(id)
	if station=="counter":
		if model.skill_level("workshop")>0: result.append("workshop")
		for cell in Atlas.data().cells:
			if cell.branch=="trade" and cell.id not in ["meadow","market"] and model.skill_level(cell.id)>0: result.append(cell.id)
		for id in ["home_sale","product_sale","receive_chain","receive_mail"]: result.append(id)
	elif station=="post" and goods.quantity(["forward:"+str(model.area)])>0: result.append("collect_forward")
	return result

func choices(model,station: String,id: String,r: int) -> Array:
	if id=="product_sale": return Counter.DISH_NAMES.keys()
	if not Atlas.cell(id).is_empty():
		if Atlas.cell(id).branch=="carry": return Freight.choices(self,station,id,r)
		return Counter.choices(self,model,id,r)
	return ["use"]

func perform(model,station: String,id: String,r: int,c: String) -> String:
	if id not in options(model,station): return ""
	var cell:=Atlas.cell(id)
	if r<=0 or r> (model.skill_level(id) if not cell.is_empty() else 1) or c not in choices(model,station,id,r): return ""
	goods.adopt_legacy(model)
	var outcome: String=""
	match id:
		"home_sale":
			var batch: Array=goods.take(["home"],999999)
			if not batch.is_empty():
				Counter.pay(self,model,batch,0 if last_rescued else _sale_orders(model,batch))
				outcome=receipt
		"product_sale":
			var item:=Counter.first_item(self,c)
			if not item.is_empty():
				model.coins+=item.value
				items.erase(item)
				outcome="成品售出 · %d 币" % int(item.value)
		"receive_chain","receive_mail":
			var prefix: String="chain:" if id=="receive_chain" else "sent:"
			var count:=0
			for area in G.AREAS: count+=goods.move([prefix+area],"home",999999)
			if count>0:
				if id=="receive_chain": model.earn_garden_proof("carry_service_route")
				outcome="已按批号领取 %d 份蜜" % count
		"collect_forward":
			var n:=goods.move(["forward:"+str(model.area)],"hand",maxi(0,int(model.capacity())-goods.quantity(G.HAND)))
			if n>0: outcome="已领取转签的 %d 份蜜" % n
		_:
			if cell.branch=="carry": outcome=Freight.run(self,model,station,id,r,c)
			else: outcome=Counter.run(self,model,id,r,c)
	if outcome!="":
		goods.sync_hand(model)
		receipt=outcome
	return outcome

func snapshot() -> Dictionary:
	var affected: Dictionary={}
	for lot in goods.lots:
		var tag:=str(int(lot.trip))
		if goods.rescues.has(tag): affected[tag]=true
	return {"v":1,"rescues":affected,"lots":goods.lots.duplicate(true),"trip":trip.duplicate(true),"settings":settings.duplicate(true),
		"plans":plans.duplicate(true),"items":items.duplicate(true),"samples":samples.duplicate(true),"returns":returns,
		"visitors":visitors.duplicate(),"steady":steady,"rescued":last_rescued}

func restore(data) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	if data.get("v")!=1 or not G.valid(data.get("lots")): return false
	if not data.get("rescues",{}) is Dictionary: return false
	for tag in data.get("rescues",{}):
		if not tag is String or not tag.is_valid_int() or int(tag)<0 or data.rescues[tag]!=true: return false
	for key in ["settings","trip","plans"]:
		if not data.get(key) is Dictionary: return false
	for key in ["items","samples","visitors"]:
		if not data.get(key) is Array: return false
	for item in data.items:
		if not item is Dictionary or item.get("kind") not in Counter.DISH_NAMES or not item.get("place") is String: return false
		for key in ["size","value","due","fee"]:
			if not _number(item.get(key)): return false
	for sample in data.samples:
		if not sample is Dictionary or sample.get("colour") not in ["blue","rose"]: return false
		for key in ["trip","fee","n"]:
			if not _number(sample.get(key)): return false
	if not _number(data.get("returns")) or typeof(data.get("steady")) not in [TYPE_INT,TYPE_FLOAT] or not data.get("rescued") is bool: return false
	if not is_finite(float(data.steady)) or data.steady<0 or data.steady>2.01: return false
	for plan in data.plans.values():
		if not plan is Dictionary: return false
	goods.lots=data.lots.duplicate(true)
	goods.rescues=data.get("rescues",{}).duplicate()
	for key in ["settings","trip","plans","items","samples","visitors"]: set(key,data[key].duplicate(true))
	returns=data.returns
	steady=data.steady
	last_rescued=data.rescued
	return true

static func _number(v) -> bool:
	return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(v)) and v>=0 and v<=100000000 and floor(v)==v
