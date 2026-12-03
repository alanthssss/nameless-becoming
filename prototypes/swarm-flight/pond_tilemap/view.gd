extends "res://region_game/view.gd"
## Reuse the existing hand-painted actors; TileMapLayer owns the floor.

const PlaceDressing = preload("res://region_game/landscape.gd")
var _landscape := {}
var _shore_plants: Array[Dictionary] = []

func _bloom_texture() -> Texture2D:
	return null

func _draw() -> void:
	if model == null or model.field == null: return
	_world_offset = -model.camera_offset
	draw_set_transform(_world_offset)
	PlaceDressing.draw_floor(self,_landscape)
	var actors: Array[Dictionary] = []
	for decoration in _landscape.get("actors",[]):
		if _visible(decoration.p): actors.append({"kind":"landscape","y":decoration.p.y,"data":decoration})
	for plant in _shore_plants:
		if _visible(plant.p): actors.append({"kind":"shore","y":plant.p.y,"data":plant})
	for flower in model.field.flowers:
		_ground_shadow(_resource_root(flower),Vector2(18,5),.13)
		actors.append({"kind":"flower","y":_flower_depth(flower),"data":flower})
	for item in model.field.materials:
		var root_at: Vector2 = item.anchor+MeadowLayout.FIBER_SPAN*(Vector2(.65,.99)-MeadowLayout.FIBER_SOCKET)*MeadowLayout.material_scale(item.band)
		_ground_shadow(root_at,Vector2(23,7),.17)
		actors.append({"kind":"material","y":root_at.y,"data":item})
		if item.dropped: actors.append({"kind":"material_drop","y":item.p.y+6,"data":item})
	actors.append({"kind":"entry","y":model.field.layout.nodes[0].p.y+SIGN_FOOT.y,"p":model.field.layout.nodes[0].p})
	_bee_shadow(model.p+BEE_FOOT,Vector2(16,5))
	actors.append({"kind":"player","y":model.p.y+BEE_FOOT.y})
	actors.sort_custom(func(a,b): return float(a.y)<float(b.y))
	for actor in actors:
		match actor.kind:
			"landscape": PlaceDressing.draw_actor(self,actor.data)
			"shore": _draw_shore_plant(actor.data)
			"flower": _draw_living_flower(actor.data)
			"material": _draw_living_material(actor.data)
			"material_drop": _draw_material_drop(actor.data)
			"entry": _draw_entry(actor.p)
			"player":
				_draw_working_bee()
				_draw_bag()
	_draw_resource_feedback()
	_draw_region_effects()
	draw_set_transform(Vector2.ZERO)

func dress(coast: PackedVector2Array) -> void:
	_landscape = PlaceDressing.build(model.field,true)
	_shore_plants.clear()
	# Small irregular groups and long open banks; roots follow the local inward
	# normal rather than pointing at a remote route node across a concave bay.
	var targets := [Vector2(330,305),Vector2(650,265),Vector2(1300,310),Vector2(1650,420),Vector2(1220,665),Vector2(1050,1000),Vector2(390,650)]
	for index in targets.size():
		var nearest := coast[0]
		var tangent := Vector2.RIGHT
		for i in coast.size():
			var next := coast[(i+1)%coast.size()]
			var point := Geometry2D.get_closest_point_to_segment(targets[index],coast[i],next)
			if point.distance_squared_to(targets[index])<nearest.distance_squared_to(targets[index]):
				nearest=point
				tangent=(next-coast[i]).normalized()
		var inward := tangent.orthogonal()
		if not FieldLayout.walkable(model.field.layout,nearest+inward*38,20): inward=-inward
		for j in 3 if index%2==0 else 2:
			var foot := nearest+inward*(38.0+float(j%2)*13.0)+tangent*(float(j)-.7)*30.0
			if not FieldLayout.walkable(model.field.layout,foot,24): continue
			# Preserve the material/flower interaction silhouettes.
			if foot.distance_to(Vector2(920,937))<68: continue
			_shore_plants.append({"p":foot-Vector2(0,9),"normal":-inward,"size":.72 if j==0 else .48+float(index%2)*.10,"kind":0 if j==0 else 2})

func _draw_shore_plant(plant: Dictionary) -> void:
	var at: Vector2 = plant.p
	var scale: float = plant.size
	var alpha := .32 if model.p.distance_to(at) < 85 else .82
	if int(plant.kind) == 4:
		# Small bank stones sit partly in the soil and mark the soft shoreline.
		var stone := PackedVector2Array([at+Vector2(-19,5),at+Vector2(-16,-6),at+Vector2(-5,-12),at+Vector2(12,-9),at+Vector2(21,2),at+Vector2(12,8)])
		_ground_shadow(at+Vector2(0,7),Vector2(23,6),.13)
		draw_colored_polygon(stone,Color("a3a17a") if area_key == "pond" else Color("969a83"))
		draw_polyline(PackedVector2Array([at+Vector2(-15,-5),at+Vector2(-5,-10),at+Vector2(11,-7)]),Color("dad0a1"),2,true)
	elif int(plant.kind) == 0:
		var span := Vector2(116,62)*scale
		draw_texture_rect_region(THICKET,Rect2(at-Vector2(span.x*.5,span.y-8),span),Rect2(45,45,1680,755),Color(.86,.90,.76,alpha))
	else:
		var root := at+Vector2(0,9)
		_ground_shadow(root,Vector2(21,5),.13)
		for leaf in 3:
			var tip := root+Vector2(float(leaf-1)*29,-22-float(leaf%2)*19)*scale
			ArtSprites.small_leaf(self,root,tip,13*scale)

func _draw_living_material(item: Dictionary) -> void:
	var span := MeadowLayout.FIBER_SPAN*MeadowLayout.material_scale(item.band)
	draw_texture_rect(preload("res://art/collection-fiber-source.webp"),Rect2(item.anchor-span*MeadowLayout.FIBER_SOCKET,span),false)
	if not item.dropped and item.phase!="empty":
		var size_factor := .3+.7*FieldLife.phase_ratio(item) if item.phase=="bud" else 1.0
		_seed_down(item.anchor,size_factor*span.y/108.0,.82,item.phase=="fading")

func _draw_material_drop(item: Dictionary) -> void:
	_seed_down(item.p,.95,1.22,false)

func _draw_resource_feedback() -> void:
	var item: Dictionary = model.field.materials[0]
	if model.p.distance_to(item.p)<model.field.stats.pulse_radius():
		_field_note(item.p+Vector2(0,-65),"飞近接绒" if item.dropped else "朝种穗振翅" if FieldLife.available(item) else "等待种穗长成",true)
	else: super._draw_resource_feedback()

func _show_pickup(event: Dictionary) -> void:
	super._show_pickup(event)
	if event.kind=="material": harvest_texts[-1].text = "纤维 +1"

func _seed_down(at: Vector2, size: float, spread: float, weathered: bool) -> void:
	var fiber_color := Color("d6c79f") if weathered else Color("f4e7bb")
	var highlight := Color("e1d2ac") if weathered else Color("fff4d6")
	for i in 7:
		var t := float(i-3)/3.0
		var root := at + Vector2(t*3.0,3.0+absf(t))*size
		var tip := root + Vector2(t*16.0*spread,-(12.0-absf(t)*5.0)+sin(float(i)*2.2)*2.0)*size
		_curve(root,root.lerp(tip,.25)+Vector2(t*2.0,0),root.lerp(tip,.72),tip,Color("bc9a62"),maxf(1.0,1.8*size))
		var tuft := 3.5+float(i%3)
		for j in 3:
			var end := tip + Vector2((float(j)-1.0)*3.8+t*3.0,-tuft+absf(float(j)-1)*1.6)*size
			draw_line(tip,end,highlight if j==1 else fiber_color,maxf(1.0,1.5*size),true)
