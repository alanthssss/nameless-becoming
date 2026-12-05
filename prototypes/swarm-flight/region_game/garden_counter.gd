extends RefCounted
const EconCatalog = preload("res://region_game/four_gardens_catalog.gd")
const G = preload("res://region_game/garden_goods.gd")
const SPECS := {
	"order":[[5,4],[5,6]], "sample":[[2,6],[3,9]], "blend":[[4,8],[6,13]],
	"counter":[[4,3],[6,6]], "feastplate":[[6,15],[8,23]],
	"trade_layaway":[[3,2],[5,4],[7,6],[9,9]], "trade_press":[[2,1],[3,2],[4,3],[6,5]],
	"trade_age":[[1,2],[2,5],[3,8]], "trade_rush":[[3,2],[4,3],[6,5],[8,8]],
	"trade_shortpair":[[5,3,7],[3,5,7],[8,2,8],[2,8,8]],
	"trade_stamp":[[3,3],[5,5],[7,8],[9,11]], "trade_toast":[[3,5],[5,7],[7,9],[9,12]],
	"trade_vertical":[[1,2],[2,4],[3,7]], "trade_opening":[[1,3],[2,5],[3,7]],
	"trade_tray":[[1,1,2],[1,2,4],[2,1,4]], "trade_series":[[2,5],[3,9],[4,14],[5,20]],
	"trade_hedgestamp":[[3,3],[5,6],[7,9],[9,12]], "trade_sieve":[[3,5],[5,7],[7,10],[9,13]],
	"trade_pairlot":[[2,4],[3,6],[4,9],[5,12]], "trade_strainer":[[3,2],[5,4],[7,6]],
	"trade_tasteflight":[[1,2],[2,5],[3,8]], "trade_partpay":[[4,4],[2,2,4],[2,2,2,2]],
	"trade_wrapping":[[2,4],[3,7],[4,11]], "trade_itinerary":[[2,4],[3,8],[4,13]],
	"trade_tasting":[[2,3],[3,6],[4,10]], "trade_board":[[2,4],[3,7],[4,10],[5,13]]
}
const DISH_NAMES := {"cake":"蜜饼","aged":"陈放蜜饼","toast":"橡果烘蜜","sieve":"蛛丝滤蜜","slice":"花露薄片","tray":"点心盘","gift":"蛛丝礼"}
const SALE_MODES := ["blend","feastplate","trade_shortpair"]
const PLAN_ACTIONS := ["trade_blind","trade_quote","trade_menu","trade_bundle","trade_ledger"]
const SOURCES := ["pond","meadow","forest","hedge"]
const COLOURS := ["blue","rose"]

static func spec(id: String,r: int) -> Array:
	return SPECS[id][r-1] if SPECS.has(id) else [r]

static func combinations(keys: Array,n: int) -> Array:
	var result := []
	for mask in range(1,1<<keys.size()):
		var selected := PackedStringArray()
		for i in keys.size():
			if mask & (1<<i): selected.append(keys[i])
		if selected.size()==n: result.append("+".join(selected))
	return result

static func choices(e,m,id: String,r: int) -> Array:
	match id:
		"workshop": return ["blue","rose","withdraw","deliver"]
		"order","counter","sample","trade_press","carry_lining": return COLOURS
		"trade_stamp","trade_series": return ["forest","cancel"]
		"trade_rush","trade_layaway": return ["pond","meadow","deliver","cancel"]
		"trade_opening": return ["reserve","deliver","cancel"]
		"trade_hedgestamp","trade_tasteflight": return ["inner","outer","cancel"]
		"trade_partpay","trade_board": return SOURCES+["deliver","cancel"]
		"trade_itinerary": return combinations(SOURCES,r+1)+SOURCES+["cancel"]
		"trade_tasting": return SOURCES+["cancel"]
		"trade_pairlot": return ["forest","hedge","cancel"]
		"trade_age","trade_strainer": return ["process","withdraw"]
		"trade_tray","trade_toast","trade_sieve","trade_vertical": return ["process","cancel"]
		"trade_blind": return (["order","trade_rush","trade_layaway","trade_stamp"] as Array).slice(0,r+1)
		"trade_quote": return (["whole","after_sample","after_process"] as Array).slice(0,r)
		"trade_bundle": return ["trade_stamp","trade_layaway","trade_itinerary","clear"]
		"trade_menu": return (["primary","secondary","fewest","highest"] as Array).slice(0,r+1)
		"trade_split": return ["first","last"]
		"trade_swap":
			var bids: Array=[]
			for i in m.skill_level("trade_layaway"): bids.append("bid_"+str(i+1))
			return bids
		"trade_wrapping": return combinations(DISH_NAMES.keys(),r+1)
		"trade_pantry","trade_buffet": return DISH_NAMES.keys()+["withdraw"]
		"trade_preorder","trade_host": return (["toast","sieve","aged","gift"] as Array).slice(0,r)+["clear"]
		"trade_ledger": return DISH_NAMES.keys()
		_: return ["use"]

static func pay(e,m,batch: Array,bonus: int) -> int:
	var value := G.ordinary(batch,"market" in m.owned)+bonus
	m.coins+=value
	for lot in batch:
		m.sold_total += int(lot.n)
		if lot.colour=="rose": m.rose_sold += int(lot.n)
	e.receipt="已成交 %d 份 · %d 币" % [G.amount(batch),value]
	return value

static func eligible(g,filter: Dictionary,n: int) -> bool:
	return g.quantity(G.COUNTER,filter)>=n

static func first_item(e,kind: String,where: String="shelf",volume:int=0) -> Dictionary:
	for item in e.items:
		if item.kind==kind and item.place==where and (volume<=0 or item.size==volume): return item
	return {}

static func clear_plan(e,id:String) -> String:
	if not e.plans.has(id) and e.goods.quantity([id])==0: return ""
	e.goods.move([id],"home",999999)
	e.plans.erase(id)
	return "原蜜已退回待售篮"

static func run(e,m,id: String,r: int,c: String) -> String:
	var g=e.goods
	var t: Array=spec(id,r)
	var n: int=t[0]
	var fee: int=t[-1]
	var plan: Dictionary=e.plans.get(id,{})
	if c=="cancel": return clear_plan(e,id)
	match id:
		"workshop":
			if c=="withdraw":
				return "样罐已拆回两份原蜜" if g.move(["wax_jar"],"home",2)==2 else ""
			if c=="deliver":
				var bulk: Dictionary=e.plans.get("trade_layaway",{})
				if bulk.is_empty() or g.quantity(["wax_jar"],{"area":bulk.area})!=2 or bulk.n-g.quantity(["trade_layaway"])<2: return ""
				g.move(["wax_jar"],"trade_layaway",2)
				if g.quantity(["trade_layaway"])==bulk.n:
					pay(e,m,g.take(["trade_layaway"],bulk.n),bulk.fee)
					e.plans.erase("trade_layaway")
					return e.receipt
				return "整罐两份原蜜已交入木匣"
			if e.trip.get("wax_jar",-1)==m.trip_index or g.quantity(["wax_jar"])>0 or not eligible(g,{"colour":c},2): return ""
			g.move(G.COUNTER,"wax_jar",2,{"colour":c})
			e.trip.wax_jar=m.trip_index
			return "两份同色蜜已封为一罐"
		"order","counter":
			if id=="counter" and not e.plans.has("order"): return ""
			e.plans[id]={"colour":c,"n":n,"fee":fee,"trip":m.trip_index+1}
			return "已写好下趟的桌牌"
		"sample":
			var limit:=maxi(1,m.skill_level("trade_split")+1)
			if e.samples.size()>=limit or not eligible(g,{"colour":c},n): return ""
			e.samples.append({"colour":c,"n":n,"fee":fee,"trip":m.trip_index+1})
			g.take(G.COUNTER,n,{"colour":c})
			return "样蜜已从售篮取出，等下一趟交另一色"
		"blend","trade_shortpair","feastplate":
			for mode in SALE_MODES: e.plans.erase(mode)
			e.plans[id]={"blue":n,"rose":int(t[1]) if id=="trade_shortpair" else n,"fee":fee,"got_blue":0,"got_rose":0}
			return "柜台将按所选配方留出成交份数"
		"trade_layaway","trade_rush","trade_stamp","trade_hedgestamp","trade_partpay","trade_board":
			if id=="trade_stamp" or id=="trade_hedgestamp":
				var f: Dictionary={"area":"forest","normal":true} if id=="trade_stamp" else {"area":"hedge","lane":c,"normal":true}
				if not eligible(g,f,n): return ""
				pay(e,m,g.take(G.COUNTER,n,f),fee)
				e.plans.erase(id)
				return e.receipt
			if c!="deliver":
				if not plan.is_empty(): return ""
				e.plans[id]={"area":c,"n":n,"fee":fee,"r":r,"step":0,"trip":m.trip_index+1,"last":-1}
				return "产地与用量已记入订单"
			if plan.is_empty(): return ""
			var f := {"area":plan.area,"normal":true}
			if id=="trade_rush" or id=="trade_board": f.trip=m.trip_index
			if id=="trade_rush" and (m.trip_index!=plan.trip or e.last_rescued): return ""
			if id=="trade_board" and (e.last_rescued or plan.last==m.trip_index or m.trip_index<plan.trip): return ""
			if id=="trade_layaway":
				var put: int=g.move(G.COUNTER,id,maxi(0,int(plan.n)-g.quantity([id])),f)
				if put==0: return ""
				if g.quantity([id])<plan.n: return "木匣已收 %d 份" % put
				pay(e,m,g.take([id],plan.n),plan.fee)
				e.plans.erase(id)
			elif id=="trade_partpay":
				var steps: Array=spec(id,plan.r)
				var size: int=steps[plan.step]
				if not eligible(g,f,size): return ""
				plan.step+=1
				var last: bool=plan.step>=steps.size()
				pay(e,m,g.take(G.COUNTER,size,f),5 if last else 0)
				if last: e.plans.erase(id)
			else:
				if not eligible(g,f,plan.n): return ""
				plan.step+=1
				plan.last=m.trip_index
				var last: bool=id!="trade_board" or plan.step>=2
				pay(e,m,g.take(G.COUNTER,plan.n,f),plan.fee if last else 0)
				if last: e.plans.erase(id)
			return e.receipt
		"trade_swap":
			var order: Dictionary=e.plans.get("trade_layaway",{})
			if order.is_empty() or order.get("swapped",false) or g.quantity(["trade_layaway"])==0: return ""
			var new_rank:=c.trim_prefix("bid_").to_int()
			var terms:=spec("trade_layaway",new_rank)
			var keep:=mini([2,4,6,8][r-1],terms[0])
			g.move(["trade_layaway"],"home",maxi(0,g.quantity(["trade_layaway"])-keep))
			order.swapped=true
			order.n=terms[0]
			order.fee=terms[1]
			order.r=new_rank
			return "木匣已换给同产地新客，需 %d 份、酬金 %d 币" % terms
		"trade_series":
			if plan.is_empty():
				plan={"n":n,"fee":fee,"step":0}
				e.plans[id]=plan
			var amount:=int(plan.step)+3
			if not eligible(g,{"area":"forest"},amount): return "林市订单需要 %d 份林缘蜜" % amount
			plan.step+=1
			pay(e,m,g.take(G.COUNTER,amount,{"area":"forest"}),plan.fee if plan.step==plan.n else 0)
			if plan.step==plan.n: e.plans.erase(id)
			return e.receipt
		"trade_opening":
			if c=="reserve":
				if not plan.is_empty(): return ""
				e.plans[id]={"due":e.returns+n,"fee":fee}
				return "林市已留档期"
			if plan.is_empty() or e.returns!=plan.due or not eligible(g,{"area":"forest"},4): return ""
			pay(e,m,g.take(G.COUNTER,4,{"area":"forest"}),plan.fee)
			e.plans.erase(id)
			return e.receipt
		"trade_press","trade_toast","trade_sieve":
			if id=="trade_press" and e.trip.get(id,-1)==m.trip_index: return ""
			var material := "acorn" if id=="trade_toast" else "silk" if id=="trade_sieve" else ""
			if material!="" and int(m.garden_materials.get(material,0))<1: return ""
			var filter := {"colour":c} if id=="trade_press" else {"area":"forest"} if id=="trade_toast" else {}
			# A recipe uses one real batch. Filtering by that origin and trip
			# prevents mixtures of regions and keeps the input out of other orders.
			if id!="trade_press":
				for lot in g.lots:
					if not g.matches(lot,G.COUNTER,filter): continue
					var candidate=filter.duplicate()
					candidate.area=lot.area
					candidate.trip=lot.trip
					if eligible(g,candidate,n):
						filter=candidate
						break
				if not filter.has("trip"): return ""
			if not eligible(g,filter,n): return ""
			var input: Array=g.take(G.COUNTER,n,filter)
			if material!="": m.garden_materials[material]-=1
			e.trip[id]=m.trip_index
			var kind := "cake" if id=="trade_press" else "toast" if id=="trade_toast" else "sieve"
			e.items.append({"kind":kind,"value":G.ordinary(input,"market" in m.owned)+fee,"size":n,"place":"shelf","due":0,"fee":0})
			return "已制成"+DISH_NAMES[kind]
		"trade_age","trade_strainer":
			var kind := "cake" if id=="trade_age" else "sieve"
			if c=="withdraw":
				for item in e.items:
					if item.place!=id: continue
					if id=="trade_strainer" and e.returns<item.due: return ""
					if e.returns>=item.due:
						item.kind="aged" if id=="trade_age" else "slice"
						item.value+=item.fee
					item.place="shelf"
					return "已取回"+DISH_NAMES[item.kind]
				return ""
			for item in e.items:
				if item.place==id: return ""
			var product:=first_item(e,kind,"shelf",0 if id=="trade_age" else n)
			if product.is_empty(): return ""
			product.place=id
			product.due=e.returns+(n if id=="trade_age" else 1)
			product.fee=fee
			return "已放上石台，等带蜜返巢"
		"trade_tray","trade_wrapping":
			var kinds: Array=Array(c.split("+")) if id=="trade_wrapping" else []
			if id=="trade_tray":
				for i in t[0]: kinds.append("toast")
				for i in t[1]: kinds.append("aged")
			elif int(m.garden_materials.get("silk",0))<1: return ""
			var chosen: Array[int]=[]
			var total := fee
			for k in kinds:
				var found:=-1
				for i in e.items.size():
					var item: Dictionary=e.items[i]
					if i not in chosen and item.place=="shelf" and item.kind==k:
						found=i
						break
				if found<0: return ""
				chosen.append(found)
				total+=int(e.items[found].value)
			chosen.sort()
			chosen.reverse()
			for i in chosen: e.items.remove_at(i)
			if id=="trade_wrapping": m.garden_materials.silk-=1
			e.items.append({"kind":"gift" if id=="trade_wrapping" else "tray","value":total,"size":1,"place":"shelf","due":0,"fee":0})
			return "已配成整件成品"
		"trade_itinerary","trade_pairlot","trade_tasting","trade_vertical","trade_tasteflight":
			return grouped_delivery(e,m,id,r,c)
		"trade_pantry","trade_buffet":
			if c=="withdraw":
				for item in e.items:
					if item.place==id:
						item.place="shelf"
						return "已取回一件成品"
				return ""
			var count:=0
			for item in e.items:
				if item.place==id:
					count+=1
					if id=="trade_buffet" and item.kind==c: return ""
			var target:=first_item(e,c)
			if target.is_empty() or count>=(2*r if id=="trade_pantry" else r): return ""
			target.place=id
			return "已摆放"+DISH_NAMES[c]
		"trade_preorder","trade_host":
			if c=="clear":
				e.settings.erase(id)
				return "已撤下桌牌"
			var names: Array=e.settings.get(id,[])
			if c in names or names.size()>=r: return ""
			names.append(c)
			e.settings[id]=names
			return "已给来客留席，所需菜品为"+DISH_NAMES[c]
		"trade_blind":
			if g.quantity(G.COUNTER)==0 or m.skill_level(c)<=0: return ""
			if e.plans.has(c): return ""
			var cup: Array=g.take(G.COUNTER,1)
			var lot: Dictionary=cup[0]
			if c=="order": e.plans.order={"colour":lot.colour,"n":5,"fee":4,"trip":m.trip_index+1}
			elif c in ["trade_rush","trade_layaway"] and not e.plans.has(c):
				e.plans[c]={"area":lot.area,"n":3,"fee":2,"r":1,"step":0,"trip":m.trip_index+1,"last":-1}
			else: e.plans[c]={"area":"forest","n":3,"fee":3,"r":1}
			return "品去了一份原蜜，已选定下趟报价"
		"trade_split":
			e.settings["first_sample"]=c
			return "交样时优先"+("最早的样单" if c=="first" else "最近的样单")
		"trade_bundle":
			if c=="clear": e.settings.erase(id)
			else:
				var uses: Array=e.settings.get(id,[])
				if c in uses or uses.size()>=r: return ""
				uses.append(c)
				e.settings[id]=uses
			return quote(e,m,"whole")
		"trade_menu":
			e.settings.sale_priority=c
			return quote(e,m,"whole")
		"trade_quote": return quote(e,m,c)
		"trade_ledger":
			var preview:=G.new()
			preview.lots=g.lots.duplicate(true)
			var raw:=preview.quantity(G.COUNTER)
			var rows:=["%s · %s" % [DISH_NAMES[c],"柜上已有一件" if not first_item(e,c).is_empty() else "柜上还缺一件"]]
			var supplies: Array=[]
			match c:
				"cake","aged": supplies=["两份同色蜜","池岸或紫花地"]
				"toast": supplies=["三份林缘蜜和一枚橡果","林缘"]
				"sieve","slice": supplies=["三份同产地蜜和一束蛛丝","花篱"]
				"tray": supplies=["一份橡果烘蜜和一块陈放蜜饼","林缘、任选一处蜜源"]
				"gift": supplies=["两类不同成品和一束蛛丝","花篱及所选菜的源区"]
			rows.append("首档备料："+supplies[0])
			if r>=2: rows.append("订单已收 %d，样柜与宴盘 %d" % [g.quantity(e.plans.keys()),g.quantity(["tin","pair","banquet","wax_jar"])])
			if r>=3:
				var short:=0
				if c in ["toast","tray","gift"]: short+=maxi(0,3-preview.quantity(G.COUNTER,{"area":"forest"}))
				if c in ["cake","aged","tray","gift"]: short+=maxi(0,2-maxi(preview.quantity(G.COUNTER,{"colour":"blue"}),preview.quantity(G.COUNTER,{"colour":"rose"})))
				if c in ["sieve","slice"]: short+=maxi(0,3-raw)
				rows.append("取料地 %s；至少再采 %d 份" % [supplies[1],short])
			if r>=4:
				var reserve:=3 if c in ["toast","sieve","slice"] else 5 if c in ["tray","gift"] else 2
				rows.append("留足备料后可直售至多 %d 份" % maxi(0,raw-reserve))
			return "　".join(rows)
	return ""

static func quote(e,m,mode: String) -> String:
	var g=e.goods
	var market: bool="market" in m.owned
	var shadow:=G.new()
	shadow.lots=g.lots.duplicate(true)
	var batch: Array=shadow.lots.filter(func(l): return l.pool in G.COUNTER)
	var value:=G.ordinary(batch,market)
	var rows := ["整篮 %d 份 · %d 币" % [G.amount(batch),value]]
	var priorities: Array=e.settings.get("trade_bundle",[]).duplicate()
	for id in e.plans:
		if id not in priorities: priorities.append(id)
	for id in priorities:
		var order: Dictionary=e.plans.get(id,{})
		if order.is_empty(): continue
		var amount:=int(order.get("n",order.get("need",0)))
		var filter: Dictionary={}
		if order.has("area"): filter.area=order.area
		if order.has("colour"): filter.colour=order.colour
		if amount<=0: continue
		var stored:=shadow.quantity([id],filter)
		var assigned:=shadow.take(G.COUNTER,maxi(0,amount-stored),filter)
		var count:=G.amount(assigned)
		var due:=maxi(0,amount-stored-count)
		var name: String=EconCatalog.cell(id).get("name","订单")
		rows.append("%s可拨 %d 份，还缺 %d 份" % [name,count,due])
		if due==0 and order.has("fee"): rows.append("本单酬金 %d 币" % int(order.fee))
	if mode=="after_sample" or mode=="after_process":
		for colour in COLOURS:
			var sample:=G.new()
			sample.lots=g.lots.duplicate(true)
			if sample.quantity(G.COUNTER,{"colour":colour})<2: continue
			var kept:=sample.take(G.COUNTER,2,{"colour":colour})
			var remaining: Array=sample.lots.filter(func(l): return l.pool in G.COUNTER)
			var delta:=value-G.ordinary(remaining,market)
			var source_name: String="蓝蜜" if colour=="blue" else "紫蜜"
			rows.append("留两份%s，现款少 %d 币" % [source_name,delta])
			if mode=="after_process": rows.append("改压蜜饼：售饼时收 %d 币" % (G.ordinary(kept,market)+1))
	return "　".join(rows)

static func grouped_delivery(e,m,id: String,r: int,c: String) -> String:
	var g=e.goods
	var t: Array=spec(id,r)
	var plan: Dictionary=e.plans.get(id,{})
	if id=="trade_itinerary" and c.contains("+"):
		if not plan.is_empty(): return ""
		e.plans[id]={"areas":Array(c.split("+")),"need":2,"fee":t[-1],"r":r}
		return "已写好产地帖，每区各交两份"
	if plan.is_empty():
		match id:
			"trade_itinerary": return ""
			"trade_pairlot": plan={"areas":["forest","hedge"],"need":t[0],"fee":t[-1],"r":r}
			"trade_tasting": plan={"areas":[],"need":1,"fee":t[-1],"r":r}
			"trade_vertical","trade_tasteflight": plan={"areas":[],"need":t[0],"fee":t[-1],"r":r}
	var f := {}
	var key:=c
	match id:
		"trade_itinerary","trade_pairlot":
			if c not in plan.areas: return ""
			f={"area":c}
		"trade_tasting":
			f={"area":c}
		"trade_vertical":
			key=""
			for lot in g.lots:
				var filter={"area":"forest","trip":lot.trip}
				if g.matches(lot,G.COUNTER,filter) and str(lot.trip) not in plan.areas and eligible(g,filter,plan.need):
					f=filter
					key=str(lot.trip)
					break
			if key=="": return ""
		"trade_tasteflight": f={"area":"hedge","lane":c}
	if id in ["trade_tasteflight","trade_vertical","trade_tasting"] and key in plan.areas: return ""
	var need: int=int(plan.need)-g.quantity([id],f)
	var moved: int=g.move(G.COUNTER,id,need,f)
	if moved<=0: return ""
	if g.quantity([id],f)>=plan.need and key not in plan.areas: plan.areas.append(key)
	e.plans[id]=plan
	var groups: int=int(plan.r)+1 if id=="trade_tasting" else 2 if id in ["trade_vertical","trade_tasteflight"] else plan.areas.size()
	if g.quantity([id])<int(plan.need)*groups: return "本单已实收 %d 份" % g.quantity([id])
	pay(e,m,g.take([id],999999),plan.fee)
	e.plans.erase(id)
	if id=="trade_itinerary": m.earn_garden_proof(id)
	return e.receipt
