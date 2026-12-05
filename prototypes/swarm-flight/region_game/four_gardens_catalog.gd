extends RefCounted
## Read-only references into the Four Gardens book, indexed by the stable design IDs.
const BOOK: JSON = preload("res://region_game/four_gardens.json")

static var _cells: Dictionary = {}
static var _ranks: Dictionary = {}
static var _rank_cells: Dictionary = {}

static func data() -> Dictionary:
	return BOOK.data

static func _index() -> void:
	if not _cells.is_empty():
		return
	for entry: Dictionary in data()["cells"]:
		_cells[entry.id] = entry
		for level: Dictionary in entry.ranks:
			_ranks[level.id] = level
			_rank_cells[level.id] = entry

static func cell(id: String) -> Dictionary:
	_index()
	return _cells.get(id, {})

static func rank(id: String) -> Dictionary:
	_index()
	return _ranks.get(id, {})

static func cell_for_rank(id: String) -> Dictionary:
	_index()
	return _rank_cells.get(id, {})
