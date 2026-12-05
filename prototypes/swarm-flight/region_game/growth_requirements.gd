extends VBoxContainer
## The journal reads purchase conditions from the same rank groups as the map.
const READY_INK := Color("395538")
const MISSING_INK := Color("803d23")
const INK := Color("443822")
const RESOURCE_NAMES := {"coins":"金币","fiber":"蝶粉","resin":"画眉羽","acorn":"橡果","silk":"蛛丝"}
const RESOURCE_SOURCES := {"coins":"回庭院交售花蜜","fiber":"在池岸振翅让蝴蝶飞开","resin":"在紫花地振翅击退画眉","acorn":"在林缘收取橡果","silk":"在花篱收取蛛丝"}
var ui
var links: Array[Button] = []
var open_group := ""
var show_completed := false
var show_remaining := false
var shown_rank := ""
var shown_rows: Array = []

static func rank_name(board, rank_id: String) -> String:
	var rank: Dictionary = board.ranks_by_id[rank_id]
	var levels: Array = board.entries[rank.cell].ranks
	var name: String = board.model.upgrade(rank_id).get("name",rank.name)
	return "%s（第 %d 档）" % [name,levels.find(rank_id)+1] if levels.size()>1 else name

static func rows_for(board, rank_id: String) -> Array:
	var m = board.model
	var rank: Dictionary = board.ranks_by_id[rank_id]
	var result: Array = []
	for group in board.prerequisite_groups(rank_id):
		var ids: Array = group.ranks
		var caption: String
		if ids.size() == 1:
			caption = rank_name(board,ids[0])
		elif int(group.minimum) == 1:
			caption = "任选 1 项 · 已学 %d" % mini(group.owned_count,1)
		else:
			caption = "累计学会 %d 档 · %d / %d" % [group.minimum,mini(group.owned_count,group.minimum),group.minimum]
		result.append({"kind":"skill","met":group.met,"text":caption,"targets":ids})
	for item in m.rank_world_conditions(rank_id):
		result.append({"kind":"world","met":item.met,"text":item.text,"targets":[]})
	var definition: Dictionary = m.upgrade(rank_id)
	var wallet: Array = m.growth_wallet()
	for i in board.UNITS.size():
		var unit: String = board.UNITS[i]
		var price: int = definition.get("cost" if unit=="coins" else unit,rank.price[i])
		var held: int = wallet[i]
		if held < price:
			result.append({"kind":"cost","met":false,"text":"还差 %d %s · %s" % [price-held,RESOURCE_NAMES[unit],RESOURCE_SOURCES[unit]],"targets":[]})
	var missing := result.filter(func(item): return not item.met)
	missing.append_array(result.filter(func(item): return item.met))
	return missing

func display(rank: Dictionary) -> void:
	var rows: Array = [] if rank.state=="owned" else rows_for(ui.board,rank.id)
	if rank.id==shown_rank and rows==shown_rows: return
	if rank.id!=shown_rank:
		open_group = ""
		show_completed = false
		show_remaining = false
	shown_rows = rows
	shown_rank = rank.id
	_render()

func _render() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	links.clear()
	visible = not shown_rows.is_empty()
	if not visible: return
	var missing: int = shown_rows.filter(func(item): return not item.met).size()
	if missing:
		_add_row(shown_rows[0])
	if missing>1:
		_fold("其余 %d 项待办" % (missing-1),"remaining",show_remaining)
		if show_remaining:
			for item in shown_rows.slice(1,missing): _add_row(item)
	var completed := shown_rows.size()-missing
	if completed:
		_fold("已满足 %d 项" % completed,"completed",show_completed)
		if show_completed:
			for item in shown_rows.slice(missing): _add_row(item)

func _fold(caption: String, key: String, expanded: bool) -> void:
	var button := _link(("▾  " if expanded else "▸  ")+caption,INK,_toggle.bind(key),"收起" if expanded else "展开查看")
	button.set_meta("group",key)
	button.add_theme_font_size_override("font_size",15)

func _add_row(item: Dictionary) -> void:
	var mark := "✓  " if item.met else ""
	var ink := READY_INK if item.met else MISSING_INK
	var ids: Array = item.targets
	if ids.is_empty():
		ui.text_line(self,mark+item.text,16,ink,true)
	elif ids.size()==1:
		_link((mark+"已学 "+item.text if item.met else "去学「"+str(item.text)+"」")+"  →",ink,ui.follow_growth_rank.bind(ids[0]),"在树上查看"+rank_name(ui.board,ids[0]))
	else:
		var key := str(ids[0])
		var expanded := open_group==key
		var trigger := _link(mark+item.text+("  ▴" if expanded else "  ▾"),ink,_toggle.bind(key),"展开可计入的成长档位")
		trigger.set_meta("group",key)
		if expanded:
			for id in ids:
				var owned: bool = ui.board.learned(id)
				_link("    "+("✓ " if owned else "◇ ")+rank_name(ui.board,id)+"  →",READY_INK if owned else INK,ui.follow_growth_rank.bind(id),"在树上查看此档")

func _link(words: String, ink: Color, callback: Callable, hint: String) -> Button:
	var b: Button = ui.action(self,words,callback)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0,27)
	b.add_theme_font_size_override("font_size",16)
	for setting in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(setting,ink)
	b.accessibility_description = hint
	b.tooltip_text = hint
	links.append(b)
	return b

func _toggle(key: String) -> void:
	match key:
		"completed": show_completed = not show_completed
		"remaining": show_remaining = not show_remaining
		_: open_group = "" if open_group==key else key
	_render()
	for link in links:
		if link.get_meta("group","")==key:
			link.grab_focus()
			break

func cycle_link(reverse: bool) -> bool:
	if links.is_empty(): return false
	var owner := get_viewport().gui_get_focus_owner()
	var current := links.find(owner) if owner is Button else -1
	var next := posmod(current+( -1 if reverse else 1),links.size()) if current>=0 else (links.size()-1 if reverse else 0)
	links[next].grab_focus()
	return true

func activate_link() -> bool:
	var owner := get_viewport().gui_get_focus_owner()
	if not owner is Button or owner not in links: return false
	owner.pressed.emit()
	return true
