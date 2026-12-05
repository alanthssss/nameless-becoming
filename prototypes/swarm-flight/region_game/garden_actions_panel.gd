extends PanelContainer

var driver
var options := OptionButton.new()
var instruction := Label.new()
var receipt := Label.new()
var confirm := Button.new()
var rows: Array = []

func setup(game) -> void:
	driver = game
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left=-275
	offset_right=275
	offset_top=-170
	offset_bottom=170
	var paper := StyleBoxFlat.new()
	paper.bg_color=Color("efdfbffb")
	paper.border_color=Color("705e41")
	paper.set_border_width_all(3)
	paper.set_corner_radius_all(12)
	for edge in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: paper.set_content_margin(edge,24)
	add_theme_stylebox_override("panel",paper)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",12)
	add_child(col)
	var title := Label.new()
	title.text="花园本领"
	col.add_child(title)
	col.add_child(options)
	col.add_child(instruction)
	col.add_child(receipt)
	for label in [title,instruction,receipt]:
		label.add_theme_color_override("font_color",Color("3d4134"))
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size",26)
	options.item_selected.connect(_select)
	var buttons:=HBoxContainer.new()
	col.add_child(buttons)
	var back:=Button.new()
	back.text="返回花园"
	back.pressed.connect(driver.close_garden_actions)
	confirm.text="使用"
	confirm.pressed.connect(_perform)
	for b in [confirm,back]:
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		buttons.add_child(b)

func show_actions(feedback: String="") -> void:
	var previous: String = rows[options.selected].id if options.selected>=0 and options.selected<rows.size() else ""
	rows=driver.garden_actions()
	options.clear()
	var selection:=0
	for i in rows.size():
		options.add_item(rows[i].label)
		if rows[i].id==previous: selection=i
	confirm.disabled=rows.is_empty()
	if rows.is_empty(): instruction.text="到书台学会本领，再到对应的花、枝梢或驿点试用。"
	else:
		options.select(selection)
		_select(selection)
	receipt.text=feedback
	show()
	options.grab_focus()

func _select(i: int) -> void:
	if i>=0 and i<rows.size(): instruction.text=rows[i].detail

func _perform() -> void:
	if options.selected<0 or options.selected>=rows.size(): return
	driver.perform_garden_action(rows[options.selected].id)
