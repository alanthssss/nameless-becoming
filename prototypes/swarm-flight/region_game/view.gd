extends "res://nectar_harvest_view.gd"
## The terrain plates are registered to the same world coordinates as the
## field coast. Leaf tips, reflections and dappled light move within their
## original paint. Roots, shores, interaction points and buildings stay fixed.
const CreatureArt = preload("res://region_game/creature_art.gd")
const JAR_SEAL: Texture2D = preload("res://art/honey-menu-seal.webp")
const CourtyardStations = preload("res://region_game/courtyard_stations.gd")
const COURTYARD_PLATE: Texture2D = preload("res://art/honey-inner-courtyard.webp")
const BasinVisitor = preload("res://region_game/basin_visitor.gd")
const EnergyDial = preload("res://nectar_energy_dial.gd")
const HABITAT_ART: Texture2D = preload("res://art/honey-field-habitats.webp")
const FieldLife = preload("res://region_greybox/model.gd")
const FieldLayout = preload("res://region_greybox/layout.gd")
const GardenLandmarks = preload("res://region_game/garden_landmarks.gd")
const FOREST_PLATE = preload("res://chipmunk_run/clearing.webp")
const HEDGE_PLATE = preload("res://art/honey-hedge-garden.webp")
const POND_PLATE: Texture2D = preload("res://art/collection-pond.webp")
const MEADOW_PLATE: Texture2D = preload("res://art/collection-meadow.webp")
const MeadowLayout = preload("res://region_game/layout.gd")
const PLATE_RECT := MeadowLayout.PLATE
const Keycaps = preload("res://region_game/wax_keycaps.gd")
const FieldNotesStyle = preload("res://region_game/field_notes_style.gd")
const FIELD_PAPER := Color("39483ef5")
const FIELD_INK := Color("fff2d5")
const FIELD_MUTED_INK := Color("e0e2cb")
const FIELD_TEXT_SIZE := 20
const FIELD_NOTE_SIZE := 18
const PICKUP_FONT_SIZE := 21
const FIELD_SIGN = preload("res://art/collection-home-sign.webp")
const BEE_FOOT := Vector2(0,25)
const SIGN_FOOT := Vector2(-67,24)
const POND_BLOOM: Texture2D = preload("res://art/collection-blue-bloom.webp")
const MEADOW_BLOOM: Texture2D = preload("res://art/collection-violet-bloom.webp")
const PLATE_SHADER = preload("res://region_game/painted_plate.gdshader")
const DEPTH_MAPS := {
	"hub": preload("res://region_game/hub_depth.svg"),
	"pond": preload("res://region_game/pond_depth.svg"),
	"meadow": preload("res://region_game/meadow_depth.svg"),
}
const SURFACE_SHADER = preload("res://region_game/painted_surface.gdshader")
const CROWN_SHADER = preload("res://region_game/painted_crown.gdshader")
# Crown bounds on a 700 × 405 registration proof of each complete illustration.
# These are the visible fronds, willow, bulrush and arch leaves already in
# the picture. Standing stems and hanging branches have opposite attachments.
const PROOF_SIZE := Vector2(700,405)
const POND_CROWNS := [
	Rect2(104,113,49,36), Rect2(302,121,50,38), Rect2(344,225,46,98),
	Rect2(549,0,77,76), Rect2(0,274,109,109), Rect2(580,244,120,129),
]
const MEADOW_CROWNS := [
	Rect2(11,205,45,33), Rect2(193,152,46,28), Rect2(231,0,84,40),
	Rect2(499,130,53,40), Rect2(75,276,72,36), Rect2(228,283,140,91),
	Rect2(575,289,116,75),
]
# Regions are measured on the full illustrations. Surface masks stay inside
# painted water or sunlit ground, clear of the shore, buildings and stations.
const HUB_PROOF := Vector2(700,438)
const HUB_CROWNS := [
	Rect2(0,100,43,67), Rect2(19,269,41,56), Rect2(532,247,120,68),
	Rect2(622,386,78,52), Rect2(5,390,86,48),
]
const POND_REFLECTIONS := [
	Rect2(45,41,169,56), Rect2(204,45,186,46), Rect2(399,44,136,54),
	Rect2(77,272,154,69), Rect2(440,299,124,59),
]
const HUB_LIGHT := [Rect2(116,352,133,53), Rect2(596,147,86,52)]
const MEADOW_LIGHT := [
	Rect2(39,171,104,43), Rect2(172,173,126,52), Rect2(546,172,74,50),
]
var station_entry := ""
var station_progress := 0.0
var basin_visitor: Sprite2D
var _paint_root: Node2D
var _painted_area := ""
var _crowns: Array[Dictionary] = []
var _surfaces: Array[Sprite2D] = []
var _life_motes: Array[Dictionary] = []
var _full_glow := 0.0
var prompt_surface := StyleBoxFlat.new()
var prompt_screen := Rect2()
var _field_note_bounds: Array[Rect2] = []

func _ready() -> void:
	super._ready()
	prompt_surface.set_corner_radius_all(14)
	prompt_surface.set_border_width_all(2)
	prompt_surface.border_color = Color("d9bf8d")
	prompt_surface.shadow_color = Color("433a2bd0")
	prompt_surface.shadow_size = 2
	prompt_surface.shadow_offset = Vector2(0,2)
	if area_key == "hub":
		basin_visitor = BasinVisitor.new()
		add_child(basin_visitor)
		basin_visitor.pose(0.0, reduced_motion)
	if feedback_font == null:
		var face_font := SystemFont.new()
		face_font.font_names = PackedStringArray(["PingFang SC", "Noto Sans CJK SC", "sans-serif"])
		feedback_font = face_font

func _process(delta: float) -> void:
	super._process(delta)
	if basin_visitor != null:
		basin_visitor.pose(clock, reduced_motion)
	if not presentation_active: return
	_full_glow = maxf(0.0,_full_glow-delta)
	for mote in _life_motes: mote.age += delta
	_life_motes = _life_motes.filter(func(m: Dictionary) -> bool: return float(m.age) < float(m.duration))

func nectar_event(event: Dictionary) -> void:
	var kind := str(event.get("kind", ""))
	if area_key == "hub":
		super.nectar_event(event)
		return
	if kind in ["harvest", "material"]:
		_show_pickup(event)
		return
	if kind == "full": _full_glow = .85
	if kind in ["pulse","pulse_empty"]:
		super.nectar_event(event)
		var stroke := pulse_rings[-1]
		stroke.power = maxi(1,int(event.get("power",1)))
		stroke.damage = maxi(0,int(event.get("damage",0)))
		stroke.counter = event.get("counter",false)
		stroke.guard_slot = event.get("guard_slot",-1)
		return
	var item: Dictionary = {}
	var id := int(event.get("id", event.get("amount", -1)))
	var material := kind.begins_with("material_")
	if model != null and model.field != null and id >= 0:
		var list: Array = model.field.materials if material else model.field.flowers
		if id < list.size(): item = list[id]
	if (kind.begins_with("flower_") or kind.begins_with("material_")) and not item.is_empty() and not bool(item.get("enabled",true)): return
	if not material and not item.is_empty() and (kind.ends_with("_bud") or kind.ends_with("_ripe") or kind.ends_with("_fading") or kind.ends_with("_empty")):
		_life_motes.append({"p":item.p,"age":0.0,"duration":0.9,
			"fall":kind.ends_with("_fading") or kind.ends_with("_empty"),
			"color":Color("c39a67") if kind.ends_with("_empty") else Color("e3c87c") if kind.ends_with("_fading") else Color("dcebb5")})
	# The controller converts collection/pulse events to the existing feedback contract.
	if kind in ["buy", "unlock", "complete"]:
		super.nectar_event(event)

func _show_pickup(event: Dictionary) -> void:
	super.nectar_event(event)
	var label := harvest_texts[-1]
	var origin: String = event.get("origin","")
	var place: String = model.area_title(origin) if event.kind=="harvest" and origin in ["forest","hedge"] else ""
	label.text = "%s%s +%d" % [place,FieldNotesStyle.PICKUP_NAMES[event.type],event.amount]
	label.color = FieldNotesStyle.PICKUP_COLORS[event.type]
	var mote := nectar_motes[-1]
	if event.type == "fiber":
		# Credit is immediate. Only the visible grains linger as the butterfly flutters clear.
		mote.duration = .55
		var slot: int = event.get("guard_slot", -1)
		if model.field != null and slot >= 0 and slot < model.field.guards.size():
			var guard = model.field.guards[slot]
			label.flight_bounds = Rect2(guard.flee_position(0), Vector2.ZERO).expand(guard.flee_position(1)).grow(26)
			var tip := CreatureArt.LIFTED_WING_TIP * Vector2(guard.flee_side, 1)
			mote.from = guard.flee_position(CreatureArt.POLLEN_RELEASE) + tip
			mote.age = -guard.times().flee * CreatureArt.POLLEN_RELEASE
	elif event.kind == "harvest":
		mote.from = event.pos
		mote.color = label.color

func _prepare_paint() -> void:
	if _painted_area == area_key: return
	_painted_area = area_key
	if is_instance_valid(_paint_root):
		remove_child(_paint_root)
		_paint_root.queue_free()
	_crowns.clear()
	_paint_root = Node2D.new()
	add_child(_paint_root)
	var home := area_key == "hub"
	var texture: Texture2D = {"hub":COURTYARD_PLATE,"pond":POND_PLATE,"meadow":MEADOW_PLATE,"forest":FOREST_PLATE,"hedge":HEDGE_PLATE}[area_key]
	var frame := Rect2(Vector2.ZERO, MeadowLayout.VIEWPORT) if home else PLATE_RECT
	var proof_size := HUB_PROOF if home else PROOF_SIZE
	var picture := Sprite2D.new()
	picture.texture = texture
	picture.centered = false
	picture.position = frame.position
	picture.scale = frame.size/texture.get_size()
	picture.z_index = -2
	if area_key in DEPTH_MAPS: picture.material = _paint_material(PLATE_SHADER, texture)
	_paint_root.add_child(picture)
	_surfaces.clear()
	if area_key in ["forest","hedge"]: return
	var placements := HUB_CROWNS if home else (POND_CROWNS if area_key == "pond" else MEADOW_CROWNS)
	for proof: Rect2 in placements:
		var uv := Rect2(proof.position/proof_size, proof.size/proof_size)
		var back := _paint_patch(texture, uv, frame, CROWN_SHADER)
		var hangs := (home and proof == HUB_CROWNS[0]) or (area_key == "pond" and proof == POND_CROWNS[3]) or (area_key == "meadow" and proof == MEADOW_CROWNS[2])
		back.material.set_shader_parameter("hanging", hangs)
		var front: Sprite2D
		if not home:
			front = _paint_patch(texture, uv, frame, CROWN_SHADER)
			front.z_index = 1
			front.material.set_shader_parameter("foreground", true)
			front.material.set_shader_parameter("hanging", hangs)
		_crowns.append({"rect":Rect2(back.position, uv.size*frame.size), "back":back, "front":front})
	_surfaces.clear()
	var water := area_key == "pond"
	var surfaces := POND_REFLECTIONS if water else (HUB_LIGHT if home else MEADOW_LIGHT)
	for proof: Rect2 in surfaces:
		var uv := Rect2(proof.position/proof_size, proof.size/proof_size)
		var patch := _paint_patch(texture, uv, frame, SURFACE_SHADER)
		patch.material.set_shader_parameter("water", water)
		_surfaces.append(patch)

func _paint_material(shader: Shader, texture: Texture2D) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.set_shader_parameter("plate_art", texture)
	paint.set_shader_parameter("depth_map", DEPTH_MAPS[area_key])
	return paint

func _paint_patch(texture: Texture2D, uv: Rect2, frame: Rect2, shader: Shader) -> Sprite2D:
	var patch := Sprite2D.new()
	patch.texture = texture
	patch.centered = false
	patch.region_enabled = true
	patch.region_rect = Rect2(uv.position*texture.get_size(), uv.size*texture.get_size())
	patch.scale = frame.size/texture.get_size()
	patch.position = frame.position+uv.position*frame.size
	patch.z_index = -1
	var paint := _paint_material(shader, texture)
	paint.set_shader_parameter("center_uv", uv.get_center())
	paint.set_shader_parameter("radii_uv", uv.size*.5)
	paint.set_shader_parameter("world_size", frame.size)
	patch.material = paint
	_paint_root.add_child(patch)
	return patch

func _canopy_offset(rect: Rect2) -> Vector2:
	if reduced_motion: return Vector2.ZERO
	var at := rect.get_center()
	# A travelling gust leads into a smaller, quicker rustle at exposed tips.
	var phase := at.x*.003 + at.y*.0017
	var gust := sin(clock*1.34-phase) * (.71 + .29*sin(clock*.68-phase*.48))
	var rustle := sin(clock*2.43-phase*1.7)
	var reach := clampf(rect.size.y*.041, 2.1, 11.5)
	var breeze := Vector2(gust+.28*rustle, .19*rustle) * reach
	if area_key == "hub": return breeze
	var half_view := MeadowLayout.VIEWPORT/(2.0*MeadowLayout.FIELD_ZOOM)
	var eye: Vector2 = model.camera_offset+half_view
	var relative := ((at-eye)/half_view).clamp(-Vector2.ONE,Vector2.ONE)
	return breeze + relative*Vector2(minf(29.0,rect.size.x*.12),minf(13.0,rect.size.y*.06))

func _update_crowns() -> void:
	var home := area_key == "hub"
	var frame := Rect2(Vector2.ZERO, MeadowLayout.VIEWPORT) if home else PLATE_RECT
	var visible_world := frame if home else Rect2(model.camera_offset,get_viewport_rect().size/MeadowLayout.FIELD_ZOOM)
	for crown in _crowns:
		var rect: Rect2 = crown.rect
		var back: Sprite2D = crown.back
		var front: Sprite2D = crown.front
		back.visible = visible_world.intersects(rect)
		if front:
			front.visible = back.visible and model.p.y+BEE_FOOT.y<rect.end.y and rect.grow(55).has_point(model.p)
		if not back.visible: continue
		var shift := _canopy_offset(rect)/frame.size
		back.material.set_shader_parameter("shift_uv",shift)
		if front and front.visible:
			front.material.set_shader_parameter("shift_uv",shift)
			front.material.set_shader_parameter("player_uv",(model.p-frame.position)/frame.size)
	for surface in _surfaces:
		surface.visible = not reduced_motion and visible_world.intersects(Rect2(surface.position, surface.region_rect.size*surface.scale))
		if surface.visible:
			surface.material.set_shader_parameter("seconds", clock)

func _draw_background() -> void:
	_prepare_paint()
	_update_crowns()

func _visible(at: Vector2, padding := 130.0) -> bool:
	return Rect2(model.camera_offset-Vector2.ONE*padding,get_viewport_rect().size/scale+Vector2.ONE*padding*2).has_point(at)

func _draw() -> void:
	if model == null: return
	if area_key == "hub":
		_frame_station()
		super._draw()
		return
	if model.field == null: return
	scale = Vector2.ONE*MeadowLayout.FIELD_ZOOM
	_prepare_paint()
	_world_offset = -model.camera_offset
	_paint_root.show()
	_paint_root.position = _world_offset
	_update_crowns()
	draw_set_transform(_world_offset)
	GardenLandmarks.draw_field(self,model)
	var actors: Array[Dictionary] = []
	_draw_field_habitats(model.field)
	for flower in model.field.flowers:
		if not bool(flower.get("enabled",true)): continue
		if _visible(flower.p):
			var foot := _resource_root(flower)
			_ground_shadow(foot+Vector2(4,1),Vector2(20,5),.23)
			actors.append({"kind":"flower","y":_flower_depth(flower),"data":flower})
	var entry: Vector2 = model.field.layout.nodes[0].p
	actors.append({"kind":"entry","y":entry.y+SIGN_FOOT.y,"p":entry})
	var field = model.field
	for guard in field.guards:
		if not field.materials[guard.slot].enabled or guard.state=="away": continue
		var at: Vector2 = guard.position()
		if not _visible(at): continue
		var foot := at+Vector2(0,32)
		if guard.state!="flee": _bee_shadow(foot,Vector2(18,4) if guard.bird else Vector2(11,3))
		var depth := foot.y
		if guard.state=="sweep": depth = maxf(depth,_flower_depth(field.flowers[guard.flower])+1)
		actors.append({"kind":"guard","y":depth,"data":guard})
	_bee_shadow(model.p+BEE_FOOT,Vector2(16,5))
	actors.append({"kind":"player","y":model.p.y+BEE_FOOT.y})
	actors.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return float(a.y) < float(b.y))
	for actor in actors:
		match actor.kind:
			"flower": _draw_living_flower(actor.data)
			"entry": _draw_entry(actor.p)
			"guard": _draw_guard(actor.data)
			"player":
				_draw_working_bee()
				_draw_bag()
	prompt_screen = Rect2()
	_field_note_bounds.clear()
	_draw_field_skills(field)
	_draw_resource_feedback()
	_draw_region_effects()
	if model.p.distance_to(entry) < 240.0:
		var label_at: Vector2 = entry + SIGN_FOOT + Vector2(0,-132)
		if model.field.at_entry():
			_field_note(label_at, "%s  回庭院" % _action_hint("interact"), true,0,false,"interact")
		else:
			_field_note(label_at,"庭院入口",false)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE/MeadowLayout.FIELD_ZOOM)
	_draw_home_bearing()
	_draw_pickup_labels()

func _draw_field_habitats(field) -> void:
	if field.region not in ["forest","hedge"]: return
	var forest: bool = field.region == "forest"
	var ids: Array = field.skills.habitat_ids
	for i in ids.size():
		var id: int = ids[i]
		var f: Dictionary = field.flowers[id]
		if not f.enabled or not _visible(f.p): continue
		var variant := (i / 2 + i % 2) % 3
		var source := Rect2(variant * 256,0 if forest else 256,256,256)
		var wall: Rect2 = field.skills.obstruction(field,id)
		var forward: Vector2 = field.skills.opening(id)
		var width := float([103,100,110][variant]) if forest else float([99,93,105][variant])
		var height := float([95,91,97][variant]) if forest else float([89,97,94][variant])
		# The atlas puts solid bark at x≈0.20 and the open lip at x≈0.58.
		# Mirror around the physical wall, so the flower always grows into the opening.
		var base := wall.get_center()+Vector2(0,4)
		draw_set_transform(_world_offset+base,0.0,Vector2(forward.x,1))
		draw_texture_rect_region(HABITAT_ART,Rect2(-width*.22,-height*.51,width,height),source)
		if not forest and not field.skills.slit_open(field,id):
			var tip := Vector2(width*.53,-height*.23)
			ArtProps.stalk(self,Vector2(2,17),Vector2(12,6),Vector2(24,-8),tip,1.7)
			ArtSprites.small_leaf(self,tip-Vector2(9,0),tip+Vector2(4,5),4)
	if not forest:
		# These longer, continuous spines flank the actual flight gap at the fork.
		# Keep fronds outside the gap and the woody spine over its collision.
		for wall: Rect2 in field.flight_hedges():
			var sign_x:=1.0 if wall.get_center().y<field.layout.nodes[2].p.y else -1.0
			var origin:=wall.get_center()
			draw_set_transform(_world_offset+origin,0.0,Vector2(sign_x,1))
			var part:=Rect2(256 if sign_x>0 else 0,256,256,256)
			draw_texture_rect_region(HABITAT_ART,Rect2(-15,-wall.size.y*.62,61,wall.size.y*1.24),part)
	draw_set_transform(_world_offset)

func _draw_field_skills(field) -> void:
	var skill = field.skills
	for f in field.flowers:
		if not f.enabled or not _visible(f.p): continue
		var habitat: String=skill.feature(field,f.id)
		var gap: float=field.p.distance_to(f.p)
		var scanned: bool=f.stock>0 and collecting and gap<=skill.amount("gather_next_open") and field.face.dot(field.p.direction_to(f.p))>.65 and field.clear_line(field.p,f.p)
		var heard: bool=skill.heard_id==f.id
		if scanned or heard: draw_arc(f.p,16,0,TAU,20,Color("e6d889"),1.8,true)
		if skill.lit(field,f.id) and field.region=="forest": draw_arc(f.p,23,-PI*.9,-PI*.1,18,Color("f5de83",.7),2.4,true)
		if f.id==skill.pivot_id or f.id==skill.leave_id:
			draw_arc(f.p,25,-PI*.75,PI*.75,22,Color("f7bd99"),3,true)
			if f.id==skill.pivot_id and gap<=skill.amount("gather_lookback") and f.stock>0:
				draw_line(field.p,field.p+field.p.direction_to(f.p)*30,Color("edd2a1"),3,true)
		for pair in skill.context.get("marked_pairs",[]).slice(0,skill.tier("gather_mapmark")):
			if pair is Array and f.id in pair: draw_circle(f.p+Vector2(0,-28),4,Color("a9d9c2"),true,-1,true)
	if skill.mark >= 0 and skill.mark_from >= 0:
		var origin: Vector2 = field.flowers[skill.mark_from].p
		var tip: Vector2 = field.flowers[skill.mark].p
		for i in range(1,7):
			var t := (float(i) + (0.0 if reduced_motion else fposmod(clock,1.0))) / 8.0
			draw_circle(origin.lerp(tip,t)+Vector2(0,-11*sin(t*PI)),2.8,Color("fce397"),true,-1,true)
		draw_arc(tip,21,0,TAU,32,Color("ffd87f"),2.0,true)
	if field.elapsed < skill.garland_until and skill.garland_to >= 0:
		draw_dashed_line(field.flowers[skill.garland_from].p,field.flowers[skill.garland_to].p,Color("ffdda0"),3.0,5.0,true,true)
	if field.fork_charge > 0.0:
		draw_arc(field.p,36,-PI*.5,-PI*.5 + TAU * field.fork_charge / field.FieldSkills.FORK_SECONDS,30,Color("bcebd6"),3.0,true)
	if field.elapsed < skill.note_until:
		_field_note(field.p+Vector2(0,72),skill.note,false)

func _draw_guard(guard) -> void:
	var at: Vector2 = guard.position()
	var facing: float = guard.facing()
	var beat := 0.0 if reduced_motion else sin(clock*(8 if guard.bird else 13) + (0.0 if guard.bird else guard.slot))
	var height := 1.0+beat*.035
	var pitch := .12 if guard.state=="warn" else 0.0
	var tint := Color.WHITE
	for stroke in pulse_rings:
		if stroke.guard_slot != guard.slot or stroke.age >= .26: continue
		var recoil := 1.0-smoothstep(.08,.26,float(stroke.age))
		tint = tint.lerp(Color("ffe0aa") if stroke.counter else Color("ffddb6"),recoil*.8)
		if not reduced_motion:
			var kick := sin(PI*clampf(stroke.age/.26,0,1))
			var away := Vector2(stroke.p).direction_to(stroke.to)
			if away.is_zero_approx(): away = stroke.direction
			at += away*kick*(7+mini(stroke.damage,3)*3)
			pitch += kick*.18*signf(away.x)*facing
	if guard.state=="flee": tint.a = 1.0-smoothstep(.65,1.0,guard.ratio())
	draw_set_transform(_world_offset+at+Vector2(0,beat*1.6),pitch*facing,Vector2(facing,height))
	CreatureArt.draw_guard(self,{"bird":"meadow","butterfly":"pond","squirrel":"forest","spider":"hedge"}[guard.species],guard.state,tint,guard.ratio(),beat)
	draw_set_transform(_world_offset)
	var field = model.field
	var skill = field.skills
	var memory: Dictionary=skill.guard_history.get(guard.slot,{})
	var observed: bool=skill.wind_marks.has(guard.slot)
	if observed:
		draw_dashed_line(guard.anchor+guard.perch,guard.anchor+guard.target,Color("f4d997"),2.2,7.0,true,true)
	if guard.species=="spider":
		draw_line(guard.web_joint(),at,Color("b7aaba",.82),1.4,true)
		if float(memory.get("web_echo",0))>field.elapsed: draw_circle(guard.web_joint(),6,Color("e5cce3"),false,2.0,true)
	if skill.pursuit==guard.slot or float(memory.get("hint_until",0))>field.elapsed:
		draw_arc(at,29,-PI*.85,PI*.75,28,Color("f8c989"),3,true)
	if guard.bird and observed and skill.amount("forage_countertell")>0 and guard.state=="sweep" and guard.times().sweep-guard.time<=skill.amount("forage_countertell"):
		draw_line(at+Vector2(-8,-40),at+Vector2(8,-40),Color("fbeaab"),3,true)
	if guard.species=="squirrel" and field.v.length()<10 and skill.amount("forage_rustle")>field.p.distance_to(at) and not field.clear_line(field.p,at):
		draw_arc(guard.anchor,20,0,PI,12,Color("e9ce92"),2.5,true)
	if guard.state == "warn":
		var axis: Vector2 = guard.direction()
		var tip := at+axis*(53 if guard.bird else 34)
		var side := axis.orthogonal()*5
		var arrow := PackedVector2Array([tip-axis*7+side,tip,tip-axis*7-side])
		draw_polyline(arrow,Color("764a37"),4,true)
		draw_polyline(arrow,Color("ffce8c"),1.8,true)
	if guard.hp>0 and model.p.distance_to(at)<guard.notice()+52:
		for i in guard.max_hp():
			var center := at+Vector2((i-(guard.max_hp()-1)*.5)*9,-43 if guard.bird else -28)
			draw_circle(center,4.2,Color("463d34"),true,-1,true)
			draw_circle(center,2.8,Color("ffc785") if i<guard.hp else Color("827767"),true,-1,true)

func _frame_station() -> void:
	var zoom := 1.0
	var focus := Vector2.ZERO
	var framing := Vector2.ZERO
	if not reduced_motion:
		if station_entry == "tree":
			var travel := smoothstep(.41,1.0,station_progress)
			zoom += travel*1.47
			focus = Vector2(786,407)
			framing = (Vector2(640,400)-focus)*travel
		elif station_entry == "shop":
			var approach := smoothstep(.02,.38,station_progress)
			zoom += .22*approach
			focus = Vector2(288,449)
	scale = Vector2.ONE*zoom
	position = focus*(1.0-zoom)+framing

func _draw_hub() -> void:
	var shop_entry := station_entry == "shop"
	var shop_t := station_progress if shop_entry else 0.0
	var sheet_t := station_progress if station_entry == "tree" else 0.0
	CourtyardStations.steelyard(self,shop_t,shop_entry)
	CourtyardStations.sheet(self,model.last_region == "meadow",sheet_t)
	# The counter's front shelf fills with sealed jars as the player sells.
	var jars := mini(6,floori(float(model.sold_total)/6))
	for i in jars:
		CourtyardStations.goods(self,CourtyardStations.JAR,Vector2(212+i*29,354),.62)
	_draw_reserve_jar()
	GardenLandmarks.courtyard(self,model)
	_bee(Vector2(421,456),.53,Vector2.LEFT,1,false,1.7,"waiting")
	_bee(Vector2(913,473),.49,Vector2.LEFT,1,false,2.9,"waiting")
	if station_entry.is_empty():
		_bee_shadow(model.p+Vector2(0,35),Vector2(22,7))
	if not reduced_motion:
		var lamp := Vector2(1011,356)
		var glint := lamp+Vector2(sin(clock*.71)*26,cos(clock*.72)*26)
		draw_line(glint-Vector2(4,0),glint+Vector2(4,0),Color(1,.97,.78,.65),1.3,true)
		draw_line(glint-Vector2(0,4),glint+Vector2(0,4),Color(1,.97,.78,.65),1.3,true)
	if model.completed:
		for i in 3:
			var pose: Dictionary = Dance.pose(fposmod(clock+i*.12,1.4),"waggle",i)
			var base: Vector2 = model.HUB_DEPART+Vector2(-65+i*55,12)
			_bee(base+(Vector2.ZERO if reduced_motion else pose.offset),.62,Vector2.RIGHT,1,false,float(i),"greet")

func _draw_reserve_jar() -> void:
	var foot: Vector2 = model.HUB_RESERVE
	var prepared: bool = "reserve" in model.owned
	_ground_shadow(foot,Vector2(28,6),.20)
	if prepared:
		UIArt.painted_icon(self,"bag",foot+Vector2(0,-30),32)
	else:
		# Use the same painted vessel without its cloth lid. The shaded inner
		# rim keeps the empty mouth legible at the normal courtyard scale.
		draw_texture_rect_region(UIArt.JAR,Rect2(foot-Vector2(32,38),Vector2(64,38)),
			Rect2(225,690,800,334),Color(.76,.71,.60))
		draw_set_transform(foot-Vector2(0,38),0,Vector2(1,.27))
		draw_circle(Vector2.ZERO,28,Color("724824"),true,-1,true)
		draw_circle(Vector2.ZERO,26,Color("cf9a53"),true,-1,true)
		draw_circle(Vector2.ZERO,22,Color("5b412a"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	if model.completed:
		var press := smoothstep(.34,.73,station_progress) if station_entry == "seal" else 1.0
		var seal_at := foot + Vector2(7,lerpf(-56,-32,press))
		var radius := lerpf(10,7,press)
		draw_texture_rect(JAR_SEAL,Rect2(seal_at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,press))
	if station_entry.is_empty() and model.p.distance_to(foot)<220 and model.interaction() != "seal":
		var caption := "蜂巢的储蜜罐"
		if prepared: caption = "等你封罐"
		if model.completed: caption = "第一罐已封好"
		_label(foot+Vector2(0,-76),caption,prepared,155)

func _draw_player() -> void:
	if station_entry.is_empty() or reduced_motion:
		super._draw_player()
		return
	if station_entry == "seal":
		var press := smoothstep(0,.48,station_progress)
		var at: Vector2 = model.p.lerp(model.HUB_RESERVE+Vector2(17,-52),press)
		at.y -= 10.0*sin(PI*press)
		_bee(at,.8,Vector2.DOWN,1.0,false,0.0,"depart",0.0,model.energy_stage())
		return
	var at := CourtyardStations.bee_position(station_entry,station_progress,model.p)
	var next := CourtyardStations.bee_position(station_entry,minf(1.0,station_progress+.015),model.p)
	var face := at.direction_to(next)
	if station_entry == "shop" and station_progress > .45: face = Vector2.RIGHT
	if face.is_zero_approx(): face = Vector2.LEFT
	var size := lerpf(1.0,.65,smoothstep(.05,.33,station_progress))
	if station_entry == "tree": size *= 1.0-.55*smoothstep(.65,.98,station_progress)
	_bee(at,size,face,1.0,false,0.0,"depart",0.0,model.energy_stage())
	_draw_bag_at(at,face,size)

func _bloom_texture() -> Texture2D:
	return MEADOW_BLOOM if area_key == "meadow" else POND_BLOOM

func _resource_root(flower: Dictionary) -> Vector2:
	var id := int(flower.id)
	return flower.p+Vector2(float(id%3-1)*4,29+float((id*7)%6)*3.8+(5.0 if area_key=="meadow" else 0.0))

func _flower_contact(flower: Dictionary) -> bool:
	return (collecting and not model.harvest_needs_release and model.field.pulse_flash <= 0
		and model.field.guard_hurt_left <= 0 and model.field.cargo < model.field.harvest_capacity(model.field._locked.size()==2,flower.id)
		and int(flower.stock)>0 and int(flower.id) in model.field._locked and not model.field.guard_blocks(int(flower.id)))

func _flower_depth(flower: Dictionary) -> float:
	var ground := _resource_root(flower).y
	return minf(ground,model.p.y+BEE_FOOT.y-1) if _flower_contact(flower) else ground

func _flower_visual_point(flower: Dictionary) -> Vector2:
	var at: Vector2 = flower.p
	if not reduced_motion and flower.phase != "empty":
		at += Vector2(sin(clock*1.5+float(flower.id)*.7)*1.5,0)
		if model.field.guard_blocks(int(flower.id)):
			at.x += 4.5*sin(model.field.flower_guard(int(flower.id)).ratio()*TAU)
		if _flower_contact(flower):
			var pull := smoothstep(0.0,.85,float(flower.progress))
			at += at.direction_to(model.p) * (pull*5.0)
	return at

func _draw_living_flower(flower: Dictionary) -> void:
	if not bool(flower.get("enabled",true)): return
	var phase := str(flower.phase)
	var root := _resource_root(flower)
	var ratio := FieldLife.phase_ratio(flower)
	var purple: bool = model.campaign_economy.color_for(area_key,flower.id) == "rose"
	if phase == "empty":
		var calyx := root+Vector2(5,-24.0+ratio*4)
		ArtProps.stalk(self,calyx,calyx+Vector2(-6,4),root+Vector2(-3,-11),root,2.4)
		_ellipse(calyx,Vector2(4.7,3.3),Color("ac9765"))
		_ellipse(root,Vector2(13,4),Color("67724c"))
		ArtSprites.small_leaf(self,root,root+Vector2(-13,-6),5)
		ArtSprites.small_leaf(self,root,root+Vector2(12,-5-ratio*6),5+ratio*3)
		return
	var at := _flower_visual_point(flower)
	var opening := .35+.65*ratio if phase == "bud" else 1.0-ratio*.28 if phase == "fading" else 1.0
	var bloom := MEADOW_BLOOM if purple else POND_BLOOM
	var head_size := .82+float((int(flower.id)*7)%6)*.064
	var width := (51.0 if purple else 46.0)*head_size
	var span := Vector2.ZERO
	var join := at+Vector2(0,14)
	if bloom != null:
		span = bloom.get_size()*(width/bloom.get_width())
		join = at+Vector2(0,span.y*.48)
	elif purple:
		join = at+Vector2(30,15)
	if phase == "bud": join = root.lerp(join,.48+ratio*.52)
	if phase == "fading": join += Vector2(3,ratio*8)
	var habit := sin(float(flower.id)*2.39996)
	var bend := Vector2(8.0*habit,0)
	var neck := join.lerp(root,.33)+bend
	var lower := join.lerp(root,.70)+bend*.65
	# Monotonic controls keep a short bud stem from folding through itself.
	ArtProps.stalk(self,join,neck,lower,root,3.2)
	for t in [.50,.78]:
		var petiole: Vector2 = join.bezier_interpolate(neck,lower,root,t)
		var reach := Vector2((-22.0 if t<.6 else 20.0)+habit*4.0,-12.0+habit*3.0)
		ArtSprites.small_leaf(self,petiole,petiole+reach,8)
	ArtSprites.small_leaf(self,root,root+Vector2(-23.0+habit*5.0,-7),10)
	ArtSprites.small_leaf(self,root,root+Vector2(17,-12.0-habit*6.0),9)
	var tint := Color("b8c58c") if phase == "bud" else Color.WHITE.lerp(Color("b6a483"),ratio*.72) if phase == "fading" else Color.WHITE
	if not _flower_contact(flower) and model.p.y+BEE_FOOT.y < root.y and model.p.distance_to(at) < 46: tint.a = .75
	var working := _flower_contact(flower)
	var tug := sin(clock*13)*.052 if working and not reduced_motion else 0.0
	var fold := Vector2(opening,.70+opening*.30)
	if bloom != null:
		draw_set_transform(_world_offset+join,tug+habit*.08,fold)
		draw_texture_rect(bloom,Rect2(-span*Vector2(.5,.97),span),false,tint)
	else:
		draw_set_transform(_world_offset+join,tug+habit*.075,fold*head_size)
	if bloom == null and purple:
		var source := ArtProps.SNEEZE
		var pivot := Vector2(771,431)
		draw_texture_rect_region(ArtProps.FLORA,Rect2(Vector2(-30,-15)+(source.position-pivot)*.135,source.size*.135),source,tint)
	elif bloom == null:
		draw_texture_rect_region(ArtSprites.ATLAS,Rect2(Vector2(0,-14)+(ArtSprites.FLOWER.position-ArtSprites.FLOWER_PIVOT)*.115,ArtSprites.FLOWER.size*.115),ArtSprites.FLOWER,tint)
	draw_set_transform(_world_offset)
	if int(flower.stock)>0:
		var nectar := at+Vector2(0,ratio*6 if phase == "fading" else 0)
		draw_circle(nectar,6,Color(1,.88,.50,.20))
		draw_circle(nectar,3.1,Color("ffe9a0"))
		draw_circle(nectar+Vector2(-1,-1),1,Color("fff8db"))
	if phase == "fading" and not reduced_motion:
		var fall := fposmod(clock*.65+float(flower.id)*.21,1.0)
		_ellipse(at+Vector2(18+sin(fall*PI)*9,fall*43),Vector2(3,1.5),Color(.74,.59,.37,(1-fall)*.65))

func _draw_entry(at: Vector2) -> void:
	var foot := at+SIGN_FOOT
	var span := FIELD_SIGN.get_size()*(81.0/FIELD_SIGN.get_height())
	_ground_shadow(foot,Vector2(16,4),.16)
	draw_texture_rect(FIELD_SIGN,Rect2(foot-span*Vector2(.53,.98),span),false)

func _field_bee_pose() -> Dictionary:
	var field = model.field
	var facing: Vector2 = field.face
	var at: Vector2 = field.p
	var body_scale := .82
	var gathering := false
	for id in field._locked:
		var flower: Dictionary = field.flowers[int(id)]
		if not _flower_contact(flower): continue
		gathering = true
		var towards: Vector2 = at.direction_to(flower.p)
		if not towards.is_zero_approx(): facing = towards
		at += facing*minf(8.0,at.distance_to(flower.p))
		if not reduced_motion: at.y += sin(clock*13)*1.1
		break
	if not reduced_motion and harvest_recoil > 0: at.y -= sin(harvest_recoil/.24*PI)*4
	var push := 0.0
	if not gathering and not pulse_rings.is_empty() and pulse_rings[-1].age < .23:
		var stroke := pulse_rings[-1]
		facing = stroke.direction
		if reduced_motion:
			push = .7
		else:
			var age: float = stroke.age
			var brace := sin(PI*clampf(age/.080,0,1))
			var extend := sin(PI*clampf((age-.045)/.185,0,1))
			at += facing*(extend*8-brace*6)
			body_scale *= 1.0-brace*.11+extend*.07
			push = extend
	return {"p":at,"face":facing,"size":body_scale,"push":push}

func _draw_working_bee() -> void:
	if area_key == "hub":
		super._draw_working_bee()
		return
	var pose := _field_bee_pose()
	_bee(pose.p,pose.size,pose.face,1.0,false,0.0,"leader",pose.push,model.energy_stage())

func _draw_bag() -> void:
	if area_key == "hub":
		super._draw_bag()
		return
	var pose := _field_bee_pose()
	_draw_bag_at(pose.p,pose.face,pose.size)

func _draw_resource_feedback() -> void:
	var field = model.field
	if field.departed and field.at_entry(): return
	if field.guard_hurt_left > 0:
		_field_note(model.p+Vector2(0,-98),"被撞开 · 体力 −3",false)
		return
	var focus := {}
	var best := INF
	var active_count := 0
	for flower in field.flowers:
		if not bool(flower.get("enabled",true)): continue
		var at: Vector2 = flower.p
		var distance: float = field.p.distance_to(at)
		if distance>field.stats.harvest_radius() or not field.clear_line(field.p,at): continue
		if _flower_contact(flower):
			_draw_nectar_status(flower,active_count==0)
			active_count+=1
			if not reduced_motion:
				for i in 3:
					var t := fposmod(clock*1.5+float(i)/3,1)
					var q := at.lerp(model.p,t)+Vector2(0,-sin(t*PI)*7)
					draw_circle(q,2,Color(1,.91,.59,.3+t*.5))
		# On release the closest flower shows its own stock. While harvesting,
		# the active locks above already identify the exact targets.
		if distance<best:
			best = distance
			focus = flower
	if active_count>0: return
	# Only idle prompts wait for a recent swing. New flower contact shows immediately.
	if not pulse_rings.is_empty() and pulse_rings[-1].age < .18: return
	var target = field.pulse_target(aim_direction)
	var can_gather: bool = not focus.is_empty() and int(focus.stock)>0 and field.cargo<field.harvest_capacity(false,focus.id) and not field.guard_blocks(focus.id)
	if target != null and (not can_gather or (field.flower_guard(focus.id)==target and not model.harvest_needs_release)):
		var label := {"butterfly":"振翅扬粉","bird":"振翅击画眉","squirrel":"振翅取橡果","spider":"振翅取蛛丝"}[target.species] as String
		if "fork1" in field.stats.owned: label = "按住蓄力 · 松开分岔风"
		elif target.bird: label = "画眉回身 · 振翅" if target.state=="recover" else "振翅击画眉"
		_field_note(target.position()+Vector2(0,-80),"%s  %s" % [_action_hint("pulse"),label],true,0,false,"pulse")
	elif not focus.is_empty():
		_draw_nectar_status(focus,true)

func _action_hint(action: String) -> String:
	var driver := get_parent()
	if driver != null and driver.has_method("control_hint"): return driver.control_hint(action)
	return "E / 左键" if action == "interact" else "Q / 右键"

func _nectar_caption(flower: Dictionary) -> String:
	if _flower_contact(flower): return "采蜜中"
	if flower.phase == "empty": return "花期已过"
	if flower.phase == "bud": return "花苞渐开"
	if flower.has("nectar_wait"): return "补蜜中" if flower.phase=="ripe" else "将谢 · 补蜜中"
	if model.field.cargo >= model.field.harvest_capacity(model.field._locked.size()==2,flower.id): return "蜜囊已满"
	if model.harvest_needs_release: return "松开再按住 %s" % _action_hint("interact")
	if model.field.guard_blocks(flower.id): return "守花者掠过中"
	return ("按住 %s  采蜜" if flower.phase == "ripe" else "花将谢 · 按住 %s  采蜜") % _action_hint("interact")

func _draw_nectar_status(flower: Dictionary, show_caption: bool) -> void:
	var cap: String = _nectar_caption(flower) if show_caption else ""
	var anchor: Vector2 = _flower_visual_point(flower) + Vector2(0,-94)
	if flower.phase in ["empty","bud"]:
		if show_caption: _field_note(anchor,cap,false)
		return
	var glass := Color("3d493b")
	var gold := Color("ffd175")
	var cream := Color("fff0bf")
	var radius := 16.0
	var icon := anchor
	if not cap.is_empty():
		var can_work: bool = int(flower.stock) > 0 and model.field.cargo < model.field.capacity() and not model.field.guard_blocks(flower.id)
		var action := "interact" if cap.contains("按住") else ""
		var tag := _field_note(anchor, cap, can_work, 42, false, action)
		icon = Vector2(tag.position.x + 21, tag.get_center().y)
	draw_circle(icon,radius,glass,true,-1,true)
	draw_arc(icon,radius-1,0,TAU,40,Color("bda777"),1.4,true)
	var drop := PackedVector2Array()
	for xy: Vector2 in [Vector2(0,-9),Vector2(2,-5),Vector2(5,-1),Vector2(6,2),Vector2(5.7,5),Vector2(4.5,7),Vector2(2,8.5),Vector2(0,9),Vector2(-2,8.5),Vector2(-4.5,7),Vector2(-5.7,5),Vector2(-6,2),Vector2(-5,-1),Vector2(-2,-5)]:
		drop.append(icon+xy)
	var fill: float = model.field.nectar_fill(flower)
	if fill >= 1.0:
		draw_colored_polygon(drop,gold)
	elif fill > .025:
		var top := icon.y+9.0-fill*18.0
		var fluid := PackedVector2Array([Vector2(icon.x-8,top),Vector2(icon.x+8,top),icon+Vector2(8,10),icon+Vector2(-8,10)])
		for liquid in Geometry2D.intersect_polygons(drop,fluid):
			if not Geometry2D.triangulate_polygon(liquid).is_empty(): draw_colored_polygon(liquid,gold)
	drop.append(drop[0])
	draw_polyline(drop,cream,1.5,true)
	if _flower_contact(flower):
		var centre := _flower_visual_point(flower)
		var end := -PI*.5 + TAU*maxf(.01,float(flower.progress))
		draw_arc(centre,17,0,TAU,40,Color("64543d"),2.5,true)
		draw_arc(centre,17,-PI*.5,end,40,Color("ffe4a7"),3.5,true)

func _draw_region_effects() -> void:
	if model.field.guard_hurt_left > 0:
		var t := clampf(model.field.guard_hurt_left/.35,0,1)
		var center: Vector2 = model.p
		for i in 5:
			var ray := Vector2.from_angle(i*TAU/5+.3)
			draw_line(center+ray*22,center+ray*(25+t*6),Color("ffc196",t),2.5,true)
	for stroke in pulse_rings:
		_draw_wing_stroke(stroke)
	var pose := _field_bee_pose()
	var pocket := _bag_position(pose.p,pose.face,pose.size)
	for mote in nectar_motes:
		if reduced_motion or mote.age < 0: continue
		var t: float = clampf(mote.age/mote.duration,0,1)
		if mote.get("material") == "fiber":
			_draw_falling_pollen(mote.from, pocket, t)
			continue
		var q: Vector2 = mote.from.lerp(pocket,smoothstep(0,1,t))
		q.y -= sin(t*PI)*26
		if mote.has("material"):
			CreatureArt.draw_material(self,mote.material,q,26*(1-t*.30))
		else:
			var radius := 6.8*(1-t*.34)
			draw_circle(q,radius+1,Color("94682c"),true,-1,true)
			draw_circle(q,radius,mote.get("color", Color("f7c655")),true,-1,true)
			draw_circle(q-Vector2(1.4,1.6),radius*.32,Color("fff6cd"))
			if t < .55:
				for i in 4:
					var tip: Vector2 = mote.from + Vector2.from_angle(TAU*i/4+.4)*(8+t*27)
					draw_circle(tip,2.4*(1-t),Color("ffe4a0",1-t))
	for mote in _life_motes:
		var t: float = float(mote.age)/float(mote.duration)
		for i in 4:
			var at: Vector2 = mote.p+Vector2(float(i-2)*7+sin(t*PI+float(i))*5,(t*28 if mote.fall else -t*22))
			var tone: Color = mote.color
			tone.a = (1-t)*.65
			_ellipse(at,Vector2(2.7,1.4),tone)

func _draw_falling_pollen(origin: Vector2, pocket: Vector2, t: float) -> void:
	# A loose pinch falls under its own weight before the grains converge on the bag.
	var fall := smoothstep(0.0, .55, t)
	var gather := smoothstep(.35, 1.0, t)
	for offset: Vector2 in [Vector2(-8, 14), Vector2(4, 18), Vector2(-1, 9), Vector2(9, 11)]:
		var grain := (origin + offset * fall).lerp(pocket, gather)
		draw_circle(grain, 2.1, Color("799a99"), true, -1, true)
		draw_circle(grain - Vector2(.4, .5), 1.5, Color("e2efdf"), true, -1, true)

# The curved rim is widest at its crest and closes to a fine tip at each end.
func _draw_wing_stroke(stroke: Dictionary) -> void:
	var origin: Vector2 = stroke.p
	var target: Vector2 = stroke.to
	var axis := origin.direction_to(target)
	if axis.is_zero_approx(): axis = stroke.direction
	var side := axis.orthogonal()
	var power := clampi(stroke.power,1,3)
	var age: float = stroke.age
	var travel := .48 if reduced_motion else smoothstep(.018,.165,age)
	var fade := 1.0-smoothstep(.17,.38,age)
	var start := origin + axis*minf(20,origin.distance_to(target))
	var crest := start.lerp(target,travel)
	var arc_size := (21.0+travel*10+power*4)*(.85 if stroke.empty else 1.0)
	var depth := arc_size*.53
	var width := 4.5+power*2
	var rim := PackedVector2Array()
	for i in 13:
		var u := (i-6)/6.0
		rim.append(crest + side*(u*arc_size) - axis*(u*u*depth))
	var paint := rim.duplicate()
	for i in range(11,0,-1):
		var u := (i-6)/6.0
		paint.append(rim[i]-axis*(1.0-u*u)*width)
	var ink := Color("775b43",fade*(.65 if stroke.empty else .93))
	draw_colored_polygon(paint,Color("e8cb91",fade*(.75 if stroke.empty else .96)))
	draw_polyline(rim,ink,2.5,true)
	var highlight := PackedVector2Array()
	for i in range(2,10): highlight.append(rim[i]-axis*2)
	draw_polyline(highlight,Color("fff4d2",fade),2.6 if power==1 else 4.0,true)
	if power>1:
		var inner := PackedVector2Array()
		for i in range(4,12): inner.append(rim[i]-axis*(width+4))
		draw_polyline(inner,Color("dca967",fade*.9),2.8,true)

	if stroke.damage <= 0 or age > .32: return
	var bloom := 1.0 if reduced_motion else smoothstep(.025,.17,age)
	var opacity := (1.0-smoothstep(.17,.32,age))*bloom
	var count := 3+mini(stroke.damage,3)
	for i in count:
		var ray := axis.rotated(lerpf(-1.35,1.35,float(i)/(count-1)))
		var along := (15+4*(i%2))*bloom
		var foot := target + ray*along
		var tip := foot + ray*(5+3*(i%2)+power)
		draw_line(foot,tip,Color("805b3b",opacity),4.6,true)
		draw_line(foot,tip,Color("ffda8c" if stroke.counter else "f9e4ad",opacity),2.8,true)
		draw_circle(tip+ray*4,2.2,Color("ffeab7",opacity),true,-1,true)

func pickup_label_layout() -> Array[Rect2]:
	var result: Array[Rect2] = []
	var occupied: Array[Rect2] = _field_note_bounds.duplicate()
	var bee_center: Vector2 = (model.p - model.camera_offset) * MeadowLayout.FIELD_ZOOM
	occupied.append(Rect2(bee_center - Vector2(24, 22), Vector2(48, 44)))
	var interface = get_parent().get("ui")
	if is_instance_valid(interface) and is_instance_valid(interface.get("field_hud")):
		occupied.append_array(interface.field_hud.pickup_obstacles())
	var safe := get_viewport_rect().grow(-6)
	for item in harvest_texts:
		if item.has("flight_bounds"):
			var flight: Rect2 = item.flight_bounds
			occupied.append(Rect2((flight.position - model.camera_offset) * MeadowLayout.FIELD_ZOOM, flight.size * MeadowLayout.FIELD_ZOOM))
	for item in harvest_texts:
		var extent := feedback_font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, PICKUP_FONT_SIZE).ceil() + Vector2(10, 12)
		var origin: Vector2 = (item.p - model.camera_offset) * MeadowLayout.FIELD_ZOOM
		var preferred := origin - Vector2(extent.x * .5, extent.y + 12)
		var box := _place_pickup_label(preferred, extent, safe, occupied)
		result.append(box)
		occupied.append(box.grow(3))
	return result

func _place_pickup_label(preferred: Vector2, extent: Vector2, safe: Rect2, occupied: Array[Rect2]) -> Rect2:
	var origin := preferred.round().clamp(safe.position, safe.end - extent)
	# A label can sit against either edge of a prompt or a previous pickup.
	var xs: Array[float] = [origin.x]
	var ys: Array[float] = [origin.y]
	for block in occupied:
		xs.append(block.position.x - extent.x)
		xs.append(block.end.x)
		ys.append(block.position.y - extent.y)
		ys.append(block.end.y)
	var best := Rect2(origin, extent)
	var best_score := INF
	for x in xs:
		for y in ys:
			var candidate := Rect2(Vector2(x, y).clamp(safe.position, safe.end - extent), extent)
			var delta := (candidate.position - origin) * Vector2(1.0, 2.7)
			var score := delta.length_squared()
			if score >= best_score: continue
			if occupied.any(func(block: Rect2) -> bool: return candidate.intersects(block)): continue
			if score == 0: return candidate
			best = candidate
			best_score = score
	return best

func _draw_pickup_labels() -> void:
	if harvest_texts.is_empty(): return
	var boxes := pickup_label_layout()
	for i in harvest_texts.size():
		var item := harvest_texts[i]
		var box := boxes[i]
		var ink: Color = item.color
		var baseline := box.position + Vector2(0, 5 + feedback_font.get_ascent(PICKUP_FONT_SIZE))
		if not reduced_motion:
			baseline.y += 4 * (1.0 - smoothstep(0.0, .22, item.age))
			ink.a = 1.0 - smoothstep(.72, 1.0, item.age)
		draw_string_outline(feedback_font, baseline, item.text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, PICKUP_FONT_SIZE, 4, Color("423643", ink.a))
		draw_string(feedback_font, baseline, item.text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, PICKUP_FONT_SIZE, ink)

# The anchor and its tail stay in world coordinates as the camera moves.
func _field_note(at: Vector2, words: String, active: bool, mark_width := 0, screen_space := false, action := "") -> Rect2:
	var pixels := 22 if active else 19
	var keys := PackedStringArray()
	var prefix := ""
	var driver := get_parent()
	if not action.is_empty() and driver and driver.has_method("control_hint"):
		var hint := _action_hint(action)
		var split := words.find(hint)
		if split >= 0:
			prefix = words.left(split)
			words = words.substr(split+hint.length()).strip_edges()
			for slot in (["pad"] if driver.input_device=="pad" else ["key","mouse"]):
				keys.append_array(driver.bindings.labels(action,slot))
			if keys.is_empty(): keys.append("未绑定")
	var key_widths := PackedFloat32Array()
	var key_space := 0.0
	for key in keys:
		var width := maxf(36,feedback_font.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+15)
		key_widths.append(width)
		key_space += width+5
	key_space += maxi(0,keys.size()-1)*25
	var prefix_width := feedback_font.get_string_size(prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	var text_width := feedback_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
	var extent := Vector2(ceilf(text_width+mark_width+prefix_width+key_space+31),48 if active else 39)
	var bounds := get_viewport_rect() if screen_space else Rect2(model.camera_offset,get_viewport_rect().size/scale)
	var center := at.clamp(bounds.position+extent/2+Vector2(5,5),bounds.end-extent/2-Vector2(5,13))
	var box := Rect2((center-extent/2).round(),extent)
	if not screen_space:
		var avoid := Rect2(model.p-Vector2(26,26),Vector2(52,52))
		for guard in model.field.guards:
			if not model.field.materials[guard.slot].enabled or guard.hp<=0: continue
			if model.p.distance_to(guard.position())<=guard.notice()+55:
				var span := Vector2(106,88) if guard.bird else Vector2(68,65)
				avoid = avoid.merge(Rect2(guard.position()-span*.55,span))
		if box.grow(12).intersects(avoid):
			box.position.y = maxf(bounds.position.y+5,avoid.position.y-15-extent.y)
	if screen_space and box.intersects(prompt_screen.grow(7)):
		box.position.y = clampf(prompt_screen.end.y+12,5,bounds.end.y-extent.y-5)
	prompt_surface.bg_color = Color("793e2b") if screen_space and model.energy_is_low() else (Color("35594e") if active else Color("3f5147"))
	draw_style_box(prompt_surface,box)
	if not screen_space:
		var x := clampf(at.x,box.position.x+15,box.end.x-15)
		var tip := PackedVector2Array([Vector2(x-9,box.end.y-2),Vector2(x,box.end.y+9),Vector2(x+9,box.end.y-2)])
		draw_colored_polygon(tip,prompt_surface.bg_color)
		draw_polyline(tip,prompt_surface.border_color,1.8,true)
		prompt_screen = Rect2((box.position-model.camera_offset)*scale,box.size*scale)
	_field_note_bounds.append((box if screen_space else prompt_screen).grow(9))
	var cursor := box.position.x+15+mark_width
	var baseline := box.get_center().y+(feedback_font.get_ascent(pixels)-feedback_font.get_descent(pixels))/2
	if not prefix.is_empty():
		draw_string(feedback_font,Vector2(cursor,baseline),prefix,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,FIELD_INK)
		cursor += prefix_width
	for i in keys.size():
		if i:
			draw_string(feedback_font,Vector2(cursor,baseline),"或",HORIZONTAL_ALIGNMENT_LEFT,-1,17,FIELD_MUTED_INK)
			cursor+=25
		var cap := Rect2(cursor,box.get_center().y-18,key_widths[i],37)
		draw_style_box(Keycaps.q_face if keys[i]=="Q" else Keycaps.blank_face,cap)
		if keys[i]!="Q":
			draw_string(feedback_font,Vector2(cursor,baseline-2),keys[i],HORIZONTAL_ALIGNMENT_CENTER,cap.size.x,19,Keycaps.INK)
		cursor+=cap.size.x+5
	draw_string(feedback_font,Vector2(cursor,baseline),words,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels,FIELD_INK)
	return box

func _draw_home_bearing() -> void:
	var entry: Vector2 = model.field.layout.nodes[0].p
	var direction: Vector2 = (entry-model.p).normalized()
	if model.energy_is_low():
		if model.field.at_entry(): return
		var bee: Vector2 = (model.p - model.camera_offset) * MeadowLayout.FIELD_ZOOM
		var badge_at := (bee + Vector2(0,-118)).clamp(Vector2(110,26),get_viewport_rect().size-Vector2(110,26))
		var badge := _field_note(badge_at, "体力低 · 回庭院", true, 27, true)
		var centre := Vector2(badge.position.x + 18, badge.get_center().y)
		var strength := 1.0 if reduced_motion else (1.0 + cos(model.field.elapsed * TAU / EnergyDial.PULSE_SECONDS)) * .5
		var gold := Color("ebc58c").lerp(Color("ffe8a4"), strength)
		var side := direction.orthogonal()
		draw_line(centre-direction*10,centre+direction*9,gold,4,true)
		draw_colored_polygon(PackedVector2Array([centre+direction*13,centre+direction*2+side*8,centre+direction*2-side*8]),gold)
		return
	if model.p.distance_to(entry)<330 and _full_glow <= 0: return
	var at := get_viewport_rect().size - Vector2(141, 52)
	var badge := _field_note(at, "回庭院", false, 21, true)
	var side := direction.orthogonal()
	var centre := Vector2(badge.position.x + 16, badge.get_center().y)
	if _full_glow > 0:
		var alpha := minf(_full_glow*3,1)
		draw_circle(centre,13,Color("5b512e",alpha*.9),true,-1,true)
		draw_arc(centre,13,0,TAU,28,Color("f9d979",alpha),2,true)
	draw_polyline(PackedVector2Array([centre-direction*5-side*5,centre+direction*6,centre-direction*5+side*5]),Color("f5df9f"),2.5,true)
