extends "res://region_game/growth_board.gd"
## The live journal owns purchases; the field guide also shows future abilities.
signal navigated()
const Catalog := preload("res://region_game/four_gardens_catalog.gd")
const AtlasCell := preload("res://region_game/growth_catalog_cell.gd")
const DIRECTIONS := ["gather","forage","carry","flight","bloom","trade"]
const ICONS := ["gather","beat","bag","wings","supply","market","reserve"]
const OVERVIEW_LINK_LIMIT := 1.65
var entries: Dictionary = {}
var ranks_by_id: Dictionary = {}
var wallet_key: Array = []
var manual_rank := -1
var map_zoom := 1.0
var label_layout_key: Array = []

const UNITS := ["coins","fiber","resin","acorn","silk"]
var catalog: Dictionary
var cell_ids: Array[String] = []
var positions := {}
var refresh_key: Array = []

func _init() -> void:
	catalog = Catalog.data()
	for cell in catalog.cells:
		var ids := []
		for rank in cell.ranks:
			ids.append(rank.id)
			var row: Dictionary = rank.duplicate()
			row.cell = cell.id
			ranks_by_id[rank.id] = row
		var entry: Dictionary = cell.duplicate()
		entry.ranks = ids
		entry.title = cell.name
		entries[cell.id] = entry
		cell_ids.append(cell.id)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for data in entries.values():
		var node = AtlasCell.new()
		node.kind = data.id
		node.title = data.name
		node.ui_font = font
		node.hive_cell = true
		node.max_rank = data.ranks.size()
		node.size = Vector2(36,36)
		var sector := DIRECTIONS.find(data.branch)
		node.sector = sector if sector>=0 else 6
		node.icon_name = data.id if Art.JOURNAL_CELLS.has(data.id) else ICONS[node.sector]
		node.planned = false
		node.pressed.connect(select_node.bind(data.id))
		node.focus_entered.connect(_focused.bind(data.id))
		add_child(node)
		buttons[data.id] = node
	# The historical shared UI still indexes the removed shortcut during construction.
	# It remains outside this catalog and the game model cannot offer it for sale.
	var shortcut := Button.new()
	shortcut.hide()
	add_child(shortcut)
	buttons["shortcut"] = shortcut
	resized.connect(_layout)
	_layout()

func definition(id: String) -> Dictionary:
	return entries.get(id,{})

func is_revealed(id: String) -> bool:
	return entries.has(id)

func visible_ids() -> Array[String]:
	return cell_ids

func learned(id: String) -> bool:
	return id == "start" or (model != null and id in model.owned)

func _base_index(id: String) -> int:
	var cell: Dictionary = entries[id]
	return mini(rank_of(id),cell.ranks.size()-1)

func viewed_index() -> int:
	if manual_rank < 0: return _base_index(selected)
	return clampi(manual_rank,0,entries[selected].ranks.size()-1)

func rank_of(id: String) -> int:
	if model == null or not entries.has(id): return 0
	var count := 0
	for rank_id in entries[id].ranks:
		if learned(rank_id): count += 1
	return count

func next_id(id: String) -> String:
	if model == null or not entries.has(id): return ""
	var cell: Dictionary = entries[id]
	var n := rank_of(id)
	if n >= cell.ranks.size() or (id == selected and manual_rank >= 0 and manual_rank != n): return ""
	return str(cell.ranks[n]) if not model.upgrade(cell.ranks[n]).is_empty() else ""

func _current_rank(id: String) -> Dictionary:
	return ranks_by_id[entries[id].ranks[viewed_index() if id == selected else _base_index(id)]]

func inspect_data() -> Dictionary:
	var cell: Dictionary = entries[selected]
	var idx := viewed_index()
	var r: Dictionary = ranks_by_id[cell.ranks[idx]]
	var entry: Dictionary = model.upgrade(r.id) if model != null else {}
	var planned: bool = entry.is_empty() and r.id != "start"
	var state := "planned"
	if learned(r.id): state = "owned"
	elif not planned: state = "next" if idx == rank_of(selected) else "preview"
	var prices := {}
	for i in UNITS.size(): prices[UNITS[i]] = int(r.price[i])
	# The running economy may override the design price.
	for unit in UNITS:
		var key: String = "cost" if unit == "coins" else unit
		if entry.has(key): prices[unit] = int(entry[key])
	var effect := str(entry.get("description",r.effect))
	if not str(cell.get("trigger","")).is_empty():
		effect = "%s\n%s\n%s" % [cell.trigger,cell.result,effect]
	return {"id":r.id,"cell_id":cell.id,"name":entry.get("name",r.name),
		"cell_name":cell.name,"rank_index":idx,"rank_count":cell.ranks.size(),"branch":cell.branch,
		"stage":cell.act,"stage_name":catalog.acts[cell.act],"state":state,"planned":planned,
		"effect_text":effect,"feedback":r.effect,"requirements":_rank_conditions(r),"cost":prices}

func prerequisite_groups(rank_id: String) -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	if model == null or not ranks_by_id.has(rank_id): return groups
	var data: Dictionary = ranks_by_id[rank_id]
	var cell: Dictionary = entries[data.cell]
	var all_ranks: Array = data.all.duplicate()
	var choices: Array = data.any
	var count: Variant = data.count
	if int(cell.act) == 1 and rank_id != "start":
		var definition: Dictionary = model.upgrade(rank_id)
		all_ranks = definition.get("requires",[]).duplicate()
		choices = []
		count = null
		match rank_id:
			"wings1": choices = ["gather1","bag1"]
			"meadow": count = {"min":3,"ids":model.MEADOW_GROWTH_RANKS}
			"reserve": if not "twin" in all_ranks: all_ranks.append("twin")
	if cell.gate != null and cell.gate not in all_ranks: all_ranks.append(cell.gate)
	for rank_key in all_ranks:
		groups.append(_requirement_group([rank_key],1,false))
	if not choices.is_empty(): groups.append(_requirement_group(choices,1,true))
	if count is Dictionary: groups.append(_requirement_group(count.ids,count.min,true))
	return groups

func _requirement_group(ranks: Array, minimum: int, optional: bool) -> Dictionary:
	var owned_count := 0
	for rank_id in ranks:
		if learned(rank_id): owned_count += 1
	return {"ranks":ranks,"minimum":minimum,"owned_count":owned_count,
		"optional":optional,"met":owned_count >= minimum}

func select_rank(rank_id: String) -> void:
	if model == null or not ranks_by_id.has(rank_id): return
	var cell_id: String = ranks_by_id[rank_id].cell
	var index: int = entries[cell_id].ranks.find(rank_id)
	selected = cell_id
	manual_rank = -1 if index == _base_index(cell_id) else index
	select_node(cell_id)

func _rank_names(ids: Array) -> String:
	var names := PackedStringArray()
	for id in ids:
		if ranks_by_id.has(id): names.append(str(ranks_by_id[id].name))
	return "、".join(names)

func _rank_conditions(row: Dictionary) -> String:
	var words := PackedStringArray()
	for group in prerequisite_groups(row.id):
		var names := _rank_names(group.ranks)
		if not group.optional: words.append("需要 "+names)
		elif group.minimum == 1: words.append("任选一项："+names)
		else: words.append("任选 %d 档：%s" % [group.minimum,names])
	for condition in model.rank_world_conditions(row.id): words.append(condition.text)
	return " · ".join(words)

func shift_rank(step: int) -> void:
	if not entries.has(selected): return
	var target := clampi(viewed_index()+step,0,entries[selected].ranks.size()-1)
	if target == viewed_index(): return
	manual_rank = -1 if target == _base_index(selected) else target
	refresh(model)
	selected_changed.emit(selected)

func navigate(key: int, backwards := false) -> void:
	var previous := selected
	super.navigate(key,backwards)
	if selected != previous: navigated.emit()

func cycle_branch(step: int) -> void:
	var start: int = DIRECTIONS.find(entries[selected].branch)
	var branch: String = DIRECTIONS[posmod(start+step,DIRECTIONS.size())]
	for cell in entries.values():
		if cell.branch == branch:
			select_node(cell.id)
			return

func select_node(id: String) -> void:
	if model == null or not is_revealed(id): return
	if id != selected: manual_rank = -1
	selected = id
	refresh(model)
	buttons[id].grab_focus()
	selected_changed.emit(id)

func _focused(id: String) -> void:
	if model == null or id == selected: return
	select_node(id)

func refresh(next_model) -> void:
	model = next_model
	if model == null: return
	var state_key := [model.get_instance_id(),reduced_motion,model.owned.hash(),model.growth_wallet(),model.visited_meadow,model.rose_sold,model.completed,model.garden_lit,model.garden_proofs.hash(),model.feast_rung,model.at_home()]
	var selection := [selected,viewed_index()]
	if state_key == wallet_key and selection == refresh_key: return
	if state_key != wallet_key:
		wallet_key = state_key
		for data in entries.values():
			if not buttons.has(data.id): continue
			var node = buttons[data.id]
			var n := rank_of(data.id)
			node.set_rank(n)
			node.reduced_motion = reduced_motion
			if n == data.ranks.size(): node.state = "max"
			else:
				var id: String = data.ranks[n]
				var reason: String = model.locked_reason(id)
				node.state = "ready" if reason.is_empty() else ("poor" if reason.begins_with("还需") else "locked")
			node.tooltip_text = "%s · %s" % [data.name,node.state_caption()]
			node.queue_redraw()
	if not refresh_key.is_empty():
		var previous = buttons[refresh_key[0]]
		previous.selected = false
		previous.z_index = 0
		previous.queue_redraw()
	refresh_key = selection
	buttons[selected].selected = true
	buttons[selected].z_index = 2
	buttons[selected].queue_redraw()
	_layout_labels()
	queue_redraw()

func update_lod(value: float) -> void:
	map_zoom = value
	for id in entries:
		if buttons.has(id):
			buttons[id].zoom_lod = value
			buttons[id].queue_redraw()
	_layout_labels()
	queue_redraw()

func _radius() -> float:
	return minf(size.x*.475,size.y*.445)

func _grid_point(xy: Array) -> Vector2:
	var pitch := minf(size.x / 28.0,size.y / 26.0)
	return size * .5 + Vector2(float(xy[0])+.5,float(xy[1])-.5)*pitch

func point(id: String) -> Vector2:
	return positions.get(id,size*.5)

func _layout() -> void:
	for id in entries:
		positions[id] = _grid_point(entries[id].xy)
		if buttons.has(id):
			buttons[id].position = point(id)-AtlasCell.CENTER
			buttons[id].layout_radius = clampf(minf(size.x/28.0,size.y/26.0)*.27,2.2,7.2)
	_layout_labels()
	queue_redraw()

func _layout_labels() -> void:
	if not model or not font or not buttons.has(selected): return
	var current := [size,map_zoom,selected,viewed_index(),model.owned.hash()]
	if current==label_layout_key: return
	label_layout_key = current
	var obstacles: Array[Rect2] = []
	var priority: Array = [selected]
	var sources := selected_links()
	priority.append_array(sources.keys())
	# Leave the arrowheads clear even when a caption moves above its hive.
	for source in sources:
		var path := _link_path(source,selected,true)
		var start := path[0]*map_zoom
		var departure := start.move_toward(path[1]*map_zoom,19.0)
		obstacles.append(Rect2(start,Vector2.ZERO).expand(departure).grow(3.0))
		var tip: Vector2 = path[-1]*map_zoom
		var tangent: Vector2 = (path[-1]-path[-2]).normalized()
		var head_center := tip-tangent*5.5
		obstacles.append(Rect2(head_center-Vector2(8,8),Vector2(16,16)))
		if path.size()==3:
			obstacles.append(Rect2(path[1]*map_zoom-Vector2(6,6),Vector2(12,12)))
	for id in entries:
		if not buttons.has(id): continue
		var node = buttons[id]
		var radius: float = maxf(12.0,node._radius()+1.0)
		obstacles.append(Rect2(point(id)*map_zoom-Vector2.ONE*radius,Vector2.ONE*radius*2))
		node.label_rect = Rect2()
	for id in priority:
		if id!=selected and map_zoom<OVERVIEW_LINK_LIMIT: continue
		var node = buttons[id]
		var center := point(id)*map_zoom
		var radius: float = node._radius()
		var label := Vector2(ceilf(font.get_string_size(node.title,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+6,18)
		var gap := maxf(12.0,radius+1.0)+3.0
		var offsets := [Vector2(-label.x*.5,gap),Vector2(-label.x*.5,-gap-label.y),
			Vector2(gap,-label.y*.5),Vector2(-gap-label.x,-label.y*.5),
			Vector2(-label.x*.1,gap),Vector2(-label.x*.9,gap),
			Vector2(-label.x*.1,-gap-label.y),Vector2(-label.x*.9,-gap-label.y)]
		var best := Rect2()
		var min_overlap := INF
		for offset: Vector2 in offsets:
			var candidate := Rect2(center+offset,label)
			var overlap := 0.0
			for box in obstacles:
				if box.has_point(candidate.get_center()): overlap += label.x*label.y
				overlap += candidate.intersection(box).get_area()
			if overlap < min_overlap:
				best = candidate
				min_overlap = overlap
			if overlap==0: break
		obstacles.append(best.grow(1))
		node.label_rect = Rect2(best.position-center,best.size)
		node.queue_redraw()

func _draw() -> void:
	if model == null: return
	_draw_catalog_links()

## A skill with two ranks may contribute two choices to a count gate, but it
## has only one map position. Once the threshold is met, unused choices drop
## out so they do not look like outstanding obligations.
func selected_links() -> Dictionary:
	var links := {}
	for group in prerequisite_groups(_current_rank(selected).id):
		for rank_id in group.ranks:
			var source: String = ranks_by_id[rank_id].cell
			if source == selected: continue
			var obtained := learned(rank_id)
			if group.optional and group.met and not obtained: continue
			var link: Dictionary = links.get(source,{"optional":true,"met":true})
			link.optional = link.optional and group.optional
			link.met = link.met and obtained
			links[source] = link
	return links

func _hex_margin(direction: Vector2, radius: float) -> float:
	var side := fposmod(direction.angle()+PI/6.0,PI/3.0)-PI/6.0
	return (radius*cos(PI/6.0)/cos(side)+2.5)/map_zoom

func _link_path(source: String, target: String, _active: bool) -> PackedVector2Array:
	var route := PackedVector2Array()
	var path: Array = catalog.paths.get(source+"/"+target,[])
	if path.is_empty():
		route.append(point(source))
		route.append(point(target))
	else:
		for xy in path: route.append(_grid_point(xy))
	var start := route[0].direction_to(route[1])
	var end := route[-2].direction_to(route[-1])
	route[0] += start * minf(route[0].distance_to(route[1])*.4,_hex_margin(start,buttons[source]._radius()))
	route[-1] -= end * minf(route[-2].distance_to(route[-1])*.4,_hex_margin(end,buttons[target]._radius()))
	return route

## Keep the nib on the original arrival tangent so arrows still meet the
## correct hex face. Close pairs round their existing routing elbow.
func _ink_curve(path: PackedVector2Array, lean: float) -> PackedVector2Array:
	var curve := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var chord := b-a
		var bend := chord.normalized().orthogonal()*minf(chord.length()*.13,8.0/map_zoom)*lean
		var c1 := a+chord*.32+bend
		var c2 := b-chord*.30
		if path.size()==3:
			var through := path[0].direction_to(path[2])*chord.length()*.28
			if i==1: c2 = b-through
			else: c1 = a+through
		for step in range(1,13):
			curve.append(a.bezier_interpolate(c1,c2,b,step/12.0))
	return curve

func _nearby_icons(curve: PackedVector2Array, source: String, target: String, margin: float) -> PackedVector2Array:
	var bounds := Rect2(curve[0],Vector2.ZERO)
	for p in curve: bounds = bounds.expand(p)
	bounds = bounds.grow(margin)
	var nearby := PackedVector2Array()
	for id in entries:
		if id==source or id==target: continue
		var at := point(id)
		if bounds.has_point(at): nearby.append(at)
	return nearby

func _clearance(curve: PackedVector2Array, nearby: PackedVector2Array) -> float:
	var closest := INF
	for at in nearby:
		for i in range(1,curve.size()):
			var near := Geometry2D.get_closest_point_to_segment(at,curve[i-1],curve[i])
			closest = minf(closest,at.distance_squared_to(near))
	return sqrt(closest)

## Bend long routes around unrelated drawings. Ease to zero at both
## ends so the two anchors and the nib direction stay on their hex faces.
func _route_clear(curve: PackedVector2Array, nearby: PackedVector2Array, margin: float) -> PackedVector2Array:
	var best := curve
	var best_gap := _clearance(curve,nearby)
	if best_gap>=margin: return best
	var normal := curve[0].direction_to(curve[-1]).orthogonal()
	var limit := minf(2.0*margin,curve[0].distance_to(curve[-1])*.44)
	for amount in [.35,-.35,.65,-.65,1.0,-1.0]:
		var candidate := curve.duplicate()
		for i in range(1,curve.size()-1):
			var t := float(i)/(curve.size()-1)
			candidate[i] += normal*limit*float(amount)*pow(sin(PI*t),3)
		var clearance := _clearance(candidate,nearby)
		if clearance>best_gap:
			best_gap = clearance
			best = candidate
		if best_gap>=margin: break
	return best

## A continuous path uses one anti-aliased polyline per visible dash,
## including its bends. Gaps reserve bare paper for status marks.
func _draw_ink_span(curve: PackedVector2Array, distances: PackedFloat32Array, start: float, end: float, hue: Color) -> void:
	if end-start<.1/map_zoom: return
	var stroke := PackedVector2Array()
	for i in range(1,curve.size()):
		if distances[i-1]>=end: break
		if distances[i]<=start: continue
		var length := distances[i]-distances[i-1]
		if stroke.is_empty():
			var t := clampf((start-distances[i-1])/length,0,1)
			stroke.append(curve[i-1].lerp(curve[i],t))
		var t := clampf((end-distances[i-1])/length,0,1)
		stroke.append(curve[i-1].lerp(curve[i],t))
	if stroke.size()>1: draw_polyline(stroke,hue,1.85/map_zoom,true)

func _draw_ink_shaft(curve: PackedVector2Array, hue: Color, optional: bool, mark_index: int, head: float, nearby: PackedVector2Array, margin: float) -> void:
	var u := 1.0/map_zoom
	var distances := PackedFloat32Array([0.0])
	for i in range(1,curve.size()):
		distances.append(distances[-1]+curve[i-1].distance_to(curve[i]))
	var end := distances[-1]-head*.48
	var gaps: Array[Vector2] = []
	if mark_index>=0:
		gaps.append(Vector2(distances[mark_index]-6*u,distances[mark_index]+6*u))
	# Crowded routes can pass behind another drawing. Clip each such
	# crossing to the paper around that drawing, including curved segments.
	for at in nearby:
		for i in range(1,curve.size()):
			var a := curve[i-1]
			var length := distances[i]-distances[i-1]
			if length<=0: continue
			var tangent := a.direction_to(curve[i])
			var projected := (at-a).dot(tangent)
			var perpendicular := absf((at-a).cross(tangent))
			if perpendicular>=margin: continue
			var half := sqrt(margin*margin-perpendicular*perpendicular)
			var enter := maxf(0.0,projected-half)
			var leave := minf(length,projected+half)
			if leave>enter: gaps.append(Vector2(distances[i-1]+enter,distances[i-1]+leave))
	gaps.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.x<b.x)
	gaps.append(Vector2(end,end))
	var cursor := 0.0
	for gap in gaps:
		var stop := minf(gap.x,end)
		while cursor<stop:
			var dash_end := minf(cursor+6.5*u,stop) if optional else stop
			_draw_ink_span(curve,distances,cursor,dash_end,hue)
			cursor = dash_end+3.5*u if optional else dash_end
		cursor = maxf(cursor,gap.y)
		if cursor>=end: break

func _draw_link_between(source: String, target: String, info: Dictionary) -> void:
	if source == target: return
	var path := _link_path(source,target,not info.is_empty())
	var lean := .8 if (source+target).hash()%2==0 else -.8
	if info.is_empty():
		if (path[-1]-path[0]).dot(point(target)-point(source))>0:
			draw_polyline(_ink_curve(path,lean),Color("796e575e"),1.05/map_zoom,true)
		return
	var hue := Color("3c623f") if info.met else Color("934522")
	var u := 1.0/map_zoom
	var end := path[-1]
	var ray := path[-2].direction_to(end)
	var last_length := path[-2].distance_to(end)
	var head := minf(10.5*u,last_length*.7)
	if head<2*u: return
	var curve := _ink_curve(path,lean)
	var clearance: float = (buttons[target]._radius()+2.0)*u
	var nearby := _nearby_icons(curve,source,target,clearance*3.0)
	if path.size()==2: curve = _route_clear(curve,nearby,clearance)
	var mark_index := -1
	if map_zoom>=1.78 and (path.size()==3 or last_length*map_zoom>=32.0):
		mark_index = roundi((curve.size()-1)*(.5 if path.size()==3 else .375))
	if mark_index>=0:
		for at in nearby:
			if at.distance_to(curve[mark_index])<clearance+5.0*u:
				mark_index = -1
				break
	_draw_ink_shaft(curve,hue,info.optional,mark_index,head,nearby,clearance)
	# Stop the stroke beneath the nib so its rounded cap cannot blunt the tip.
	var base := end-ray*head
	var wing := ray.orthogonal()*head*.43
	draw_colored_polygon(PackedVector2Array([end,base+wing,base+ray*head*.27,base-wing*.91]),hue)
	if mark_index<0: return
	var mark := curve[mark_index]
	if info.met:
		draw_polyline(PackedVector2Array([mark+Vector2(-4.2,-.5)*u,mark+Vector2(-1.3,2.9)*u,mark+Vector2(4.1,-3.5)*u]),hue,2.0*u,true)
	else:
		draw_line(mark+Vector2(.2,-4.0)*u,mark+Vector2(-.2,.6)*u,hue,2.1*u,true)
		draw_circle(mark+Vector2(-.3,3.8)*u,1.2*u,hue,true,-1,true)

func _draw_overview_links() -> void:
	for edge in catalog.primary:
		if edge[1] != selected: _draw_link_between(edge[0],edge[1],{})

func _draw_catalog_links() -> void:
	if map_zoom<OVERVIEW_LINK_LIMIT: _draw_overview_links()
	var links := selected_links()
	for source in links:
		_draw_link_between(source,selected,links[source])
