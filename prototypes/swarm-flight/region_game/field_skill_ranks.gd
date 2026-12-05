extends RefCounted
const Economy = preload("res://region_game/four_gardens_economy.gd")
const Catalog = preload("res://region_game/four_gardens_catalog.gd")
var _owned_size := -1
var _values := {}
var _tiers := {}
var context := {}
var results := {"manual":0,"defeated":0,"counter":false,"pairs":[]}

func read_ranks(field) -> void:
	if _owned_size == field.stats.owned.size(): return
	_owned_size = field.stats.owned.size()
	_values.clear()
	_tiers.clear()
	var number := RegEx.new()
	number.compile("[0-9]+(?:[.][0-9]+)?")
	for id in field.stats.owned:
		var c := Catalog.cell_for_rank(id)
		if c.is_empty() or c.branch not in ["gather","forage"]: continue
		var r := Catalog.rank(id)
		var tier: int = c.ranks.find(r)+1
		if tier <= int(_tiers.get(c.id,0)): continue
		_tiers[c.id] = tier
		var found := number.search(r.effect)
		_values[c.id] = found.get_string().to_float() if found != null else 1.0

func amount(id: String) -> float:
	return float(_values.get(id,0.0))

func tier(id: String) -> int:
	return int(_tiers.get(id,0))

func proof(field, cell: String) -> void:
	field._event("garden_proof",-1)
	field.events[-1].proof = cell

static func color_of(field, id: int) -> String:
	return Economy.color_for(field.region,id)

func previous_region() -> String:
	var last := str(context.get("last_region",""))
	return "violet" if last=="meadow" else last
