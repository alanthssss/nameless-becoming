extends RefCounted
const G = preload("res://region_game/garden_goods.gd")
const LIMITS := {
	"pleats":[4,8], "wrap":[3,6], "relay":[6,10], "post":[4,7], "caravan":[6,10],
	"carry_basket_rim":[2,4,6,9,12], "carry_flower_sleeve":[2,3,4,6],
	"carry_measure":[2,4,6], "carry_fold_tray":[3,5,7,9,12], "carry_basket_tag":[1,2,3,4],
	"carry_counter_tin":[2,3,4], "carry_repack":[2,5,8], "carry_shellcase":[2,3,4,5,6],
	"carry_rail":[2,4,6,8], "carry_hooks":[4,4,4], "carry_liner":[1,2,3,4],
	"carry_pouch_pair":[4,6,8], "carry_lift":[3,5,7,9], "carry_manifest":[3,5,7],
	"carry_holdbatch":[2,3,4,5], "carry_silk_cradle":[3,5,7,9,12], "carry_window":[2,5,8],
	"carry_latch":[35,45,60], "carry_lining":[2,4,6,8], "carry_twin_seal":[1,2,3],
	"carry_escrow":[3,5,7,10], "carry_return_tag":[2,4,6], "carry_brace":[2,5,8],
	"carry_banquet_tray":[2,4,6,8], "carry_colour_pair":[1,2,3], "carry_return_crate":[3,5,7,10],
	"carry_forward_route":[2,4,6], "carry_service_route":[2,4,6,8], "carry_quick_table":[2,4,6],
	"carry_team_tag":[2,2], "carry_table_chest":[4,8]
}
const STATIONS := {
	"field":["wrap"],
	"entry":["carry_fold_tray","wrap"],
	"first":["relay","carry_measure","carry_basket_tag","carry_repack","wrap"],
	"second":["caravan","wrap"], "post":["post","carry_manifest","carry_holdbatch","carry_service_route","carry_return_tag","wrap"],
	"forest_rail":["carry_rail","carry_shellcase","carry_pouch_pair","carry_liner","wrap"],
	"forest_lift":["carry_lift","wrap"], "hedge_window":["carry_window","carry_silk_cradle","carry_twin_seal","carry_latch","wrap"],
	"hedge_far":["carry_window","carry_brace","carry_silk_cradle","carry_escrow","carry_return_crate","wrap"],
	"hook":["carry_hooks","wrap"],
	"counter":["carry_counter_tin","carry_manifest","carry_hooks","carry_lining","carry_banquet_tray","carry_colour_pair","carry_forward_route","carry_quick_table","carry_team_tag","carry_table_chest"]
}
const COLOUR := ["blue","rose"]

static func value(model, id: String, rank := 0) -> int:
	var level: int = model.skill_level(id) if rank == 0 else rank
	if level <= 0 or not LIMITS.has(id) or level > LIMITS[id].size(): return 0
	return LIMITS[id][level-1]

static func choices(e, station: String, id: String, rank: int) -> Array:
	match id:
		"carry_counter_tin", "carry_banquet_tray": return ["blue","rose","withdraw"]
		"carry_lining", "carry_quick_table": return COLOUR
		"carry_manifest": return COLOUR if station == "counter" else ["send"]
		"carry_hooks": return ["near","bend","far"].slice(0,rank) if station == "counter" else ["deposit"]
		"carry_forward_route": return G.AREAS
		"carry_window": return ["withdraw"] if station == "hedge_far" else ["deposit"]
		"carry_escrow": return ["deposit","withdraw"]
		"carry_return_crate": return ["mark","withdraw"]
		"carry_return_tag": return ["defer","withdraw","send"]
		"carry_table_chest": return ["blue","rose","withdraw"]
		"carry_holdbatch": return COLOUR
		"carry_colour_pair": return ["blue","rose","withdraw"]
		"carry_team_tag": return ["pond+meadow"] if rank == 1 else ["pond+meadow","pond+forest","meadow+forest"]
	return ["use"]

static func run(e,m,s: String,id: String,r: int,c: String) -> String:
	var g = e.goods
	var n := value(m,id,r)
	var free_hand := maxi(0,int(m.capacity()) - g.quantity(G.HAND))
	var at_home: bool = m.at_home()
	var route := "sent:" + str(m.area)
	var stock: Array = G.COUNTER if at_home else G.HAND
	var moved := 0
	match id:
		"wrap":
			var second: Array = [0.6,0.45,0.32,0.2]
			if e.steady < second[m.skill_level("carry_knot")]: return ""
			moved=g.move(["hand"],"sealed",maxi(0,n-g.quantity(["sealed"])))
		"carry_fold_tray","carry_brace":
			if e.trip.has(id) or id=="carry_brace" and g.quantity(["silk"])==0: return ""
			e.trip[id]=n
			return "已在这处固定托具"
		"relay","carry_measure":
			if e.trip.get("first_closed",false): return ""
			var cap := value(m,"relay") + value(m,"carry_basket_rim")
			if id=="carry_measure": cap=mini(cap,n)
			moved=g.move(stock,"first",cap)
			if moved: e.trip.first_closed=true
		"caravan":
			var target: Vector2=m.field.layout.nodes[2].p+Vector2(14,24)
			if e.trip.get("second_closed",false) or m.p.distance_to(target)>[40,65][r-1]: return ""
			moved=g.move(stock,"second",n)
			if moved: e.trip.second_closed=true
		"carry_basket_tag": moved=g.move(["first"],"waterproof",maxi(0,n-g.quantity(["waterproof"])))
		"carry_repack":
			moved=g.move(["first","waterproof"],"hand",mini(free_hand,maxi(0,n-int(e.trip.get(id,0)))))
			e.trip[id]=int(e.trip.get(id,0))+moved
		"post","carry_manifest","carry_holdbatch":
			if id=="carry_manifest" and at_home:
				e.settings[id]={"colour":c,"n":n}
				return "已写好运单"
			if e.trip.get("posted",false) or e.steady < (1.2 if m.skill_level("post")<=1 else .8): return ""
			var max_post := value(m,"post")
			var pools := ["raised","first","waterproof","second","rail","window","silk","hook","latch"]
			if id=="carry_manifest":
				var order: Dictionary=e.settings.get(id,{})
				if order.is_empty() or int(order.n)>max_post or g.quantity(pools,{"colour":order.colour})<order.n: return ""
				moved=g.move(pools,route,order.n,{"colour":order.colour})
			elif id=="carry_holdbatch":
				var filter: Dictionary={"colour":c}
				if g.quantity(["first"],filter)<1 or g.quantity(["second"],filter)<1 or max_post<2: return ""
				moved=g.move(["first"],route,mini(n,max_post-1),filter)
				moved+=g.move(["second"],route,mini(n,max_post-moved),filter)
			else: moved=g.move(pools,route,max_post)
			if moved: e.trip.posted=true
		"carry_rail","carry_pouch_pair","carry_shellcase","carry_liner","carry_lift":
			if e.trip.get(id,false): return ""
			var pool: Dictionary={"carry_rail":"rail","carry_pouch_pair":"spare","carry_shellcase":"hard","carry_liner":"tray_sealed","carry_lift":"raised"}
			var sources: Array=stock
			if id=="carry_liner": sources=["tray"]
			if id=="carry_lift": sources=["first","rail"]
			moved=g.move(sources,pool[id],n)
			if moved: e.trip[id]=true
		"carry_hooks":
			if at_home:
				e.settings.hook=c
				return "已选下一趟的挂篮位置"
			moved=g.move(stock,"hook",maxi(0,n-g.quantity(["hook"])))
		"carry_silk_cradle":
			var extra := int(e.trip.get("carry_brace",0)) if s=="hedge_far" else 0
			moved=g.move(stock,"silk",maxi(0,n+extra-g.quantity(["silk"])))
		"carry_window":
			moved=g.move(["window"],"hand",mini(n,free_hand)) if c=="withdraw" else g.move(stock,"window",n)
		"carry_latch":
			if m.p.distance_to(e.station_point(m,s))>n: return ""
			moved=g.move(["sealed"],"latch",value(m,"wrap"))
		"carry_twin_seal": moved=g.move(["sealed"],"waterproof",maxi(0,n-g.quantity(["waterproof"])))
		"carry_escrow":
			moved=g.move(["escrow:hedge"],"hand",mini(n,free_hand)) if c=="withdraw" else g.move(stock,"escrow:hedge",maxi(0,n-g.quantity(["escrow:hedge"])))
		"carry_return_tag":
			if c=="defer": moved=g.move(["first","second","rail","window"],"deferred",n)
			elif c=="withdraw": moved=g.move(["deferred"],"hand",mini(n,free_hand))
			elif not e.trip.get("posted",false):
				moved=g.move(["deferred"],route,value(m,"post"))
				if moved: e.trip.posted=true
		"carry_return_crate":
			if c=="mark":
				moved=g.move(["escrow:hedge"],"crate:"+str(m.trip_index),n)
			else:
				for lot in g.lots.duplicate():
					if not lot.pool.begins_with("crate:") or int(lot.pool.get_slice(":",1))>=m.trip_index: continue
					moved+=g.move([lot.pool],"hand",mini(n-moved,free_hand-moved))
					if moved>=mini(n,free_hand): break
		"carry_forward_route":
			moved=g.move(stock,"forward:"+c,n)
		"carry_service_route":
			if e.trip.get("chain",false): return ""
			var from := "rail" if m.area=="forest" else "window" if m.area=="hedge" else ""
			if from=="": return ""
			moved=g.move([from],"chain:"+str(m.area),n)
			if moved: e.trip.chain=true
		"carry_lining","carry_quick_table":
			e.settings[id]={"colour":c,"n":n}
			return "已选择"+("蓝蜜" if c=="blue" else "紫蜜")
		"carry_counter_tin","carry_banquet_tray","carry_colour_pair","carry_table_chest":
			var pools := {"carry_counter_tin":"tin","carry_banquet_tray":"banquet","carry_colour_pair":"pair","carry_table_chest":"chest"}
			var target: String=pools[id]
			if c=="withdraw": moved=g.move([target],"home",999999)
			elif id=="carry_table_chest":
				if g.quantity([target])>0 or g.quantity(stock,{"colour":c})<n: return ""
				moved=g.move(stock,target,n,{"colour":c})
			else:
				var filter: Dictionary={"colour":c}
				if id=="carry_colour_pair": filter.area="pond" if c=="blue" else "meadow"
				if id=="carry_counter_tin" and g.quantity([target])>g.quantity([target],filter): return ""
				var stored: int=g.quantity([target],filter) if id=="carry_colour_pair" else g.quantity([target])
				moved=g.move(stock,target,maxi(0,n-stored),filter)
		"carry_team_tag":
			var areas := c.split("+")
			if g.quantity(["sent:"+areas[0]])<=0 or g.quantity(["sent:"+areas[1]])<=0: return ""
			for area in areas: moved+=g.move(["sent:"+area],"home",999999)
	return "转交了 %d 份蜜" % moved if moved>0 else ""
