extends RefCounted
## Raw nectar keeps its harvest origin across baskets, orders and cold starts.
const AREAS := ["pond", "meadow", "forest", "hedge"]
const HAND := ["hand", "sealed", "tray", "tray_sealed", "sleeve", "lining"]
const COUNTER := ["home", "hand", "sealed", "tray", "tray_sealed", "sleeve", "lining"]
var lots: Array = []
var rescues: Dictionary = {}

func matches(lot: Dictionary, sources: Array, filters: Dictionary) -> bool:
	if lot.pool not in sources: return false
	for key in filters:
		if key=="normal":
			if filters[key]==rescues.has(str(int(lot.trip))): return false
		elif lot.get(key) != filters[key]: return false
	return true

func quantity(sources: Array, filters: Dictionary = {}) -> int:
	var n := 0
	for lot in lots:
		if matches(lot,sources,filters): n += int(lot.n)
	return n

func add(pool: String, area: String, colour: String, lane: String, trip: int, n: int) -> void:
	if n <= 0: return
	for lot in lots:
		if lot.pool == pool and lot.area == area and lot.colour == colour and lot.lane == lane and int(lot.trip) == trip:
			lot.n += n
			return
	lots.append({"pool":pool,"area":area,"colour":colour,"lane":lane,"trip":trip,"n":n})

func take(sources: Array, n: int, filters: Dictionary = {}) -> Array:
	var taken := []
	for lot in lots:
		if n <= 0: break
		if not matches(lot,sources,filters): continue
		var amount := mini(n,lot.n)
		var portion: Dictionary = lot.duplicate()
		portion.n = amount
		taken.append(portion)
		lot.n -= amount
		n -= amount
	lots = lots.filter(func(lot): return lot.n > 0)
	return taken

func put(taken: Array, pool: String) -> void:
	for lot in taken: add(pool,lot.area,lot.colour,lot.lane,lot.trip,lot.n)

func move(sources: Array, target: String, n: int, filters: Dictionary = {}) -> int:
	var taken := take(sources,n,filters)
	put(taken,target)
	return amount(taken)

static func amount(batch: Array) -> int:
	var n := 0
	for lot in batch: n += int(lot.n)
	return n

static func ordinary(batch: Array, market: bool) -> int:
	var base := 0
	for lot in batch: base += int(lot.n) * (3 if lot.colour == "rose" else 1)
	return base + (floori(base * .25) if market else 0)

func sync_hand(model) -> void:
	model.cargo.blue = quantity(HAND, {"area":"pond"})
	model.cargo.rose = quantity(HAND, {"area":"meadow"})
	for area in ["forest","hedge"]: model.garden_stock[area] = quantity(HAND, {"area":area})
	if model.field != null: model.field.cargo = quantity(HAND)

func adopt_legacy(model) -> void:
	# A v3 save knows the two original colours, each from exactly one region.
	for area in AREAS:
		var key := "blue" if area == "pond" else "rose"
		var n := int(model.cargo[key]) if area in ["pond","meadow"] else int(model.garden_stock.get(area,0))
		var recorded := quantity(HAND, {"area":area})
		if n > recorded:
			add("hand",area,"rose" if area in ["meadow","hedge"] else "blue","",model.trip_index,n-recorded)

static func valid(data) -> bool:
	if not data is Array or data.size() > 18000: return false
	for lot in data:
		if not lot is Dictionary or lot.size() != 6: return false
		for key in ["pool","area","colour","lane","trip","n"]:
			if not lot.has(key): return false
		if not lot.pool is String or lot.pool.length() > 96 or lot.area not in AREAS or lot.colour not in ["blue","rose"]: return false
		if lot.lane not in ["","inner","outer"]: return false
		for key in ["trip","n"]:
			var value = lot[key]
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or value != floor(value) or value < 0 or value > 100000000: return false
		if lot.n < 1: return false
	return true
