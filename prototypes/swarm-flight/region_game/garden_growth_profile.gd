extends "res://nectar_harvest_model.gd"
## Four Gardens uses the same paid ranks as the first jar, including in old saves.
const Catalog = preload("res://region_game/four_gardens_catalog.gd")
const GardenEconomy = preload("res://region_game/four_gardens_economy.gd")
const AREAS := ["pond","meadow","forest","hedge"]
const NECTAR := {"pond":"blue","meadow":"rose","forest":"forest","hedge":"hedge"}
const MATERIAL := {"pond":"fiber","meadow":"resin","forest":"acorn","hedge":"silk"}
const GATES := {"meadow":"meadow","forest":"forest_gate","hedge":"hedge_gate"}
const HUB_LAMP := Vector2(940,540)
const HUB_BELL := Vector2(1015,640)
var garden_stock := {"forest":0,"hedge":0}
var garden_materials := {"acorn":0,"silk":0}
var returned_nectar := {"pond":0,"meadow":0,"forest":0,"hedge":0}
var returned_acorns := 0
var garden_visited: Array[String] = []
var garden_proofs: Array[String] = []
var garden_lit := false
var feast_rung := false
var departure_stock := 0
var campaign_economy := GardenEconomy.new()
static var _definition_by_id: Dictionary = {}

func upgrade_defs() -> Array:
	if _definition_by_id.is_empty():
		for entry in super.upgrade_defs():
			if entry.id == "shortcut": continue
			if entry.id == "beat": entry.description = "振翅伤害 1 → 2，击中回身的画眉再削一格"
			_definition_by_id[entry.id] = entry
		for cell: Dictionary in Catalog.data().cells:
			for rank: Dictionary in cell.ranks:
				if rank.id == "start" or _definition_by_id.has(rank.id): continue
				var price: Array = rank.price
				_definition_by_id[rank.id] = {"id":rank.id,"name":rank.name,
					"description":rank.effect,"cost":int(price[0]),"fiber":int(price[1]),
					"resin":int(price[2]),"acorn":int(price[3]),"silk":int(price[4]),
					"branch":0,"row":int(cell.act),"requires":rank.all}
	return _definition_by_id.values()

func upgrade(id: String) -> Dictionary:
	if _definition_by_id.is_empty(): upgrade_defs()
	return _definition_by_id.get(id,{})

func skill_level(cell_id: String) -> int:
	var level := 0
	for rank: Dictionary in Catalog.cell(cell_id).get("ranks",[]):
		if rank.id == "start" or rank.id in owned: level += 1
		else: break
	return level

func growth_wallet() -> Array:
	return [coins, materials.fiber, materials.resin, garden_materials.acorn, garden_materials.silk]

func _owned_count(ids: Array) -> int:
	var total := 0
	for id in ids:
		if id == "start" or id in owned: total += 1
	return total

func signatures_learned() -> int:
	var count := 0
	for id in Catalog.data().mid:
		if skill_level(id) > 0: count += 1
	return count

func rank_world_conditions(id: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var cell := Catalog.cell_for_rank(id)
	if cell.is_empty(): return rows
	var gate = cell.gate
	if gate == "reserve":
		rows.append({"text":"在庭院为第一罐按上蜡封","met":completed})
	elif gate != null:
		rows.append({"text":str(Catalog.rank(gate).name),"met":gate in owned})
	var stamps := int(cell.get("stamps",0))
	if stamps > 0:
		rows.append({"text":"已购 %d / %d 档" % [owned.size(),stamps],"met":owned.size() >= stamps})
	match id:
		"reserve","market":
			var minimum := 6 if id == "reserve" else 1
			rows.append({"text":"到访紫花地","met":visited_meadow})
			rows.append({"text":"交售紫蜜 %d / %d" % [rose_sold,minimum],"met":rose_sold >= minimum})
		"forest_gate": rows.append({"text":"学会两种招牌本领后，在庭院出发牌左侧点亮花径灯","met":garden_lit})
		"workshop": rows.append({"text":"到访林缘","met":"forest" in garden_visited})
		"hedge_gate": rows.append({"text":"正常带回林缘蜜 %d / 4 或橡果 %d / 2" % [returned_nectar.forest,returned_acorns],"met":returned_nectar.forest >= 4 or returned_acorns >= 2})
		"banquet_board":
			for a in AREAS:
				rows.append({"text":"从%s带回一份本地蜜" % area_title(a),"met":returned_nectar[a] >= 1})
		"feast": rows.append({"text":"不同专长的实作签 %d / 2" % garden_proofs.size(),"met":garden_proofs.size() >= 2})
	return rows

static func area_title(destination: String) -> String:
	return {"hub":"蜂巢庭院","pond":"池岸花丛","meadow":"紫花地","forest":"林缘","hedge":"花篱"}.get(destination,destination)

func material_name(kind: String) -> String:
	return {"fiber":"蝶粉","resin":"画眉羽","acorn":"橡果","silk":"蛛丝"}.get(kind,kind)

func _missing_prerequisite(rank: Dictionary) -> String:
	for req in rank.all:
		if req != "start" and req not in owned: return "先学会"+str(Catalog.rank(req).name)
	if not rank.any.is_empty() and _owned_count(rank.any) == 0:
		var names := PackedStringArray()
		for req in rank.any: names.append(Catalog.rank(req).name)
		return "先学会其中一项："+"、".join(names)
	if rank.count != null and _owned_count(rank.count.ids) < rank.count.min:
		return "指定成长还差 %d 档" % (int(rank.count.min)-_owned_count(rank.count.ids))
	return ""

func locked_reason(id: String) -> String:
	if id == "shortcut": return "这片花路没有近道"
	if id in UPGRADE_IDS or id in ["supply1","supply2"]:
		return super.locked_reason(id).replace("双簇采蜜或叶间近道：任选其一","先学会双簇采蜜")
	var rank := Catalog.rank(id)
	if rank.is_empty() or id == "start": return "这项成长不能购买"
	if id in owned: return "已经拥有"
	if not at_home(): return "回蜂巢后购买"
	for requirement in rank_world_conditions(id):
		if not requirement.met: return requirement.text
	var prerequisite := _missing_prerequisite(rank)
	if not prerequisite.is_empty(): return prerequisite
	var wallet := growth_wallet()
	for i in wallet.size():
		if wallet[i] < rank.price[i]:
			return "还需 %d %s" % [rank.price[i]-wallet[i],Catalog.data().money[i]]
	return ""

func buy(id: String) -> bool:
	if not super.buy(id): return false
	var entry := upgrade(id)
	for kind in garden_materials: garden_materials[kind] -= int(entry.get(kind,0))
	return true

func earn_garden_proof(cell_id: String) -> void:
	if "banquet_board" not in owned or cell_id not in Catalog.data().caps: return
	if skill_level(cell_id) == 0 or cell_id in garden_proofs: return
	garden_proofs.append(cell_id)
	emit("garden_stamp",p)
	events[-1].label = str(Catalog.cell(cell_id).name)+" · 已取得实作签"

func light_path() -> bool:
	if not at_home() or p.distance_to(HUB_LAMP)>53 or garden_lit or not completed or signatures_learned()<2: return false
	garden_lit = true
	emit("garden_lamp",HUB_LAMP)
	return true

func ring_bell() -> bool:
	if not at_home() or p.distance_to(HUB_BELL)>55 or "feast" not in owned or feast_rung: return false
	feast_rung = true
	campaign_economy.on_feast(self)
	emit("garden_feast",HUB_BELL)
	return true

func capacity() -> int:
	return super.capacity()+campaign_economy.extra_capacity(self)

func cargo_total() -> int:
	return super.cargo_total()+int(garden_stock.forest)+int(garden_stock.hedge)

func cargo_value() -> int:
	var base: int = campaign_economy.base_value(self)
	return base+floori(base*.25) if "market" in owned else base

func sell() -> int:
	if not at_home(): return 0
	var delivered := cargo.duplicate()
	delivered.merge(garden_stock)
	var amount := cargo_total()
	var gain := cargo_value()+campaign_economy.on_sell(self,delivered)
	if gain <= 0: return 0
	coins += gain
	sold_total += amount
	rose_sold += int(cargo.rose)
	for kind in cargo: cargo[kind] = 0
	for kind in garden_stock: garden_stock[kind] = 0
	_full_announced = false
	emit("sell",HUB_SHOP,gain)
	events[-1].cargo = delivered
	return gain

func goal_text() -> String:
	if not completed:
		if "reserve" in owned: return "蜜罐已备好 · 到蜜铺右边给第一罐按上蜡封"
		return super.goal_text().replace("双簇采蜜或叶间近道 · 任选一项成长","学会双簇采蜜，为蜂巢准备储粮")
	if feast_rung: return "庭院蜜宴已开席 · 可继续研习其余花园本领"
	if "feast" in owned: return "长桌已经摆好 · 到庭院右下方的桌边敲铃开席"
	if "banquet_board" in owned: return "庭院蜜宴 · 去花园实践两种枝梢本领（实作签 %d / 2）" % garden_proofs.size()
	if "hedge_gate" in owned: return "从四片采区带蜜返巢，在书台挂起四园宴单"
	if "forest_gate" in owned: return "前往林缘，带回四份林缘蜜或两枚橡果修花篱门"
	if garden_lit: return "花径灯已点亮 · 到书台架起林缘栈桥"
	if signatures_learned() >= 2: return "回庭院出发牌左侧点亮花径灯"
	return "第一罐已封好 · 到书台任选两枝，学会两种招牌本领"
