extends PanelContainer
const Atlas = preload("res://region_game/four_gardens_catalog.gd")
const Economy = preload("res://region_game/four_gardens_economy.gd")
const NAMES := {"home_sale":"交售已卸篮蜜","product_sale":"售出柜上成品","receive_chain":"领取串站运单","receive_mail":"领取单份驿货","collect_forward":"取转签货物"}
const CHOICES := {"blue":"蓝蜜","rose":"紫蜜","inner":"内巷","outer":"外巷","pond":"池岸","meadow":"紫花地","forest":"林缘","hedge":"花篱",
	"withdraw":"取回","deposit":"存入","use":"确认","clear":"清空","process":"制作","deliver":"交货","cancel":"撤单","first":"最早一张","last":"最近一张",
	"reserve":"预订","whole":"整篮试价","after_sample":"留样试价","after_process":"加工试价","primary":"主桌优先","secondary":"副桌优先","fewest":"最省用量","highest":"最高收入",
	"mark":"勾选下趟回收货","defer":"暂缓发货","send":"发货","near":"近侧","bend":"弯道","far":"远侧"}
var model
var station := ""
var selected := ""
var perform_action: Callable
var close_panel: Callable
var heading := Label.new()
var stock := Label.new()
var skills := OptionButton.new()
var levels := OptionButton.new()
var variants := OptionButton.new()
var detail := Label.new()
var feedback := Label.new()
var confirm := Button.new()
var cancel := Button.new()
var actions: Array=[]
var values: Array=[]

func open(owner_model,station_id: String,perform: Callable,close: Callable) -> void:
	model=owner_model
	station=station_id
	perform_action=perform
	close_panel=close
	if not heading.get_parent(): _construct()
	heading.text=Economy.STATION_NAMES.get(station,station)
	actions=model.campaign_economy.options(model,station)
	skills.clear()
	for id in actions: skills.add_item(_title(id))
	if not actions.is_empty(): _select(0)
	else:
		detail.text="此处还没有可办理的货物。"
		confirm.disabled=true
	feedback.text=""
	visible=true
	skills.grab_focus()

func _construct() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var paper:=StyleBoxFlat.new()
	paper.bg_color=Color("efe1bdfc")
	for edge in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: paper.set_content_margin(edge,24.0)
	add_theme_stylebox_override("panel",paper)
	var frame:=MarginContainer.new()
	add_child(frame)
	frame.add_theme_constant_override("margin_left",24)
	frame.add_theme_constant_override("margin_right",24)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	frame.add_child(column)
	for l in [heading,stock,detail,feedback]:
		l.add_theme_color_override("font_color",Color("3e4434"))
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size",28)
	column.add_child(heading)
	column.add_child(stock)
	column.add_child(skills)
	column.add_child(detail)
	var options:=HBoxContainer.new()
	column.add_child(options)
	for button in [levels,variants]:
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		options.add_child(button)
	column.add_child(feedback)
	var row:=HBoxContainer.new()
	column.add_child(row)
	for button in [confirm,cancel]:
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(button)
	confirm.text="确认"
	cancel.text="返回"
	skills.item_selected.connect(_select)
	levels.item_selected.connect(_select_level)
	confirm.pressed.connect(_apply)
	cancel.pressed.connect(func(): if close_panel.is_valid(): close_panel.call())

func _select(index: int) -> void:
	selected=actions[index]
	levels.clear()
	var value: int=maxi(1,model.skill_level(selected))
	for i in value: levels.add_item("规格 %d" % (i+1))
	_select_level(0)
	feedback.text=""

func _select_level(i: int) -> void:
	var cell:=Atlas.cell(selected)
	var e=model.campaign_economy
	if not cell.is_empty():
		var level: Dictionary=cell.ranks[i]
		var parts:=PackedStringArray()
		for words in [cell.trigger,level.effect,cell.result]:
			if words!="": parts.append(words)
		detail.text="\n".join(parts)
	else:
		detail.text={"home_sale":"按蜜色和当前口碑结算已经卸下的这篮货。","product_sale":"选择柜上一件实物，按制作时记下的价值出售。","receive_chain":"收取经过两处设施、经驿点发回的本批货物。","receive_mail":"把驿点送到的货物移进庭院待售篮。","collect_forward":"把上次改派至本地的货物取回随身空格。"}.get(selected,"")
	variants.clear()
	values=e.choices(model,station,selected,i+1)
	for val in values: variants.add_item(_choice(val))
	confirm.disabled=values.is_empty()
	var pools: Dictionary={}
	for lot in e.goods.lots: pools[lot.pool]=int(pools.get(lot.pool,0))+int(lot.n)
	stock.text="随身 %d　庭院待售 %d　柜上成品 %d　金币 %d" % [model.cargo_total(),int(pools.get("home",0)),e.items.size(),model.coins]

func _apply() -> void:
	if not perform_action.is_valid() or values.is_empty(): return
	var ret=perform_action.call(selected,levels.selected+1,values[variants.selected])
	feedback.text=str(ret) if ret is String and not ret.is_empty() else "尚未满足这项条件，请核对上方的地点、用量和库存。"
	var level:=levels.selected
	var variant:=variants.selected
	_select_level(level)
	if variant>=0 and variant<variants.item_count: variants.select(variant)

func _title(id: String) -> String:
	var cell:=Atlas.cell(id)
	return cell.name if not cell.is_empty() else NAMES.get(id,id)

func _choice(id: String) -> String:
	if id.begins_with("bid_"):
		var terms:=Economy.Counter.spec("trade_layaway",id.trim_prefix("bid_").to_int())
		return "新单 %d 份 · 酬金 %d 币" % terms
	if id.contains("+"):
		var names:=PackedStringArray()
		for part in id.split("+"): names.append(_choice(part))
		return " ＋ ".join(names)
	if CHOICES.has(id): return CHOICES[id]
	if Economy.Counter.DISH_NAMES.has(id): return Economy.Counter.DISH_NAMES[id]
	return _title(id)
