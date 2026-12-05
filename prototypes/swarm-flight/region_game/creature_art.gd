extends RefCounted

const BUTTERFLY: Texture2D = preload("res://art/honey-butterfly-poses.webp")
const HWAMEI: Texture2D = preload("res://art/honey-hwamei-poses.webp")
const BUTTERFLY_POWDER: Texture2D = preload("res://art/honey-butterfly-powder.webp")
const SPIDER: Texture2D = preload("res://art/honey-hedge-spider-poses.webp")
const CHIPMUNK_REST: Texture2D = preload("res://chipmunk_run/crouch.webp")
const CHIPMUNK_BOUND: Texture2D = preload("res://chipmunk_run/bound.webp")
const ACORN: Texture2D = preload("res://chipmunk_run/acorn.webp")
const FEATHER: Texture2D = preload("res://art/honey-hwamei-feather.webp")
# The lifted and horizontal poses put the trailing wing tip at different points.
const LIFTED_WING_TIP := Vector2(-25, -16)
const DART_WING_TIP := Vector2(-37, 3)
const POLLEN_RELEASE := 0.20 # Fraction of the butterfly’s half-second departure.
const FRAME := Vector2(256, 192)

static func draw_guard(canvas: CanvasItem, region: String, state: String, tint := Color.WHITE, flee_progress := 0.0, wing_beat := 0.0) -> void:
	if region == "forest":
		var texture := CHIPMUNK_BOUND if state in ["warn","sweep","flee"] else CHIPMUNK_REST
		var height := 74.0
		var span := Vector2(height*texture.get_width()/texture.get_height(),height)
		canvas.draw_texture_rect(texture,Rect2(-span*.5,span),false,tint)
		return
	if region == "hedge":
		var reaching := state in ["warn","sweep","recover"]
		var source := Rect2(256 if reaching else 0,0,256,192)
		canvas.draw_texture_rect_region(SPIDER,Rect2(-32,-26,64,48),source,tint)
		return
	var bird := region == "meadow"
	var dart := state == "warn" or state == "sweep"
	var folded := dart if bird else (state == "sweep" or wing_beat < -0.25)
	if state == "flee" and flee_progress < POLLEN_RELEASE and not bird: folded = false
	var source := Rect2(Vector2(int(folded) * FRAME.x, 0), FRAME)
	var span := Vector2(108, 81) if bird else Vector2(96, 72)
	canvas.draw_texture_rect_region(HWAMEI if bird else BUTTERFLY, Rect2(-span * 0.5, span), source, tint)
	if not bird and (state != "flee" or flee_progress < POLLEN_RELEASE):
		var tip := DART_WING_TIP if folded else LIFTED_WING_TIP
		for offset: Vector2 in [Vector2.ZERO, Vector2(3, 1), Vector2(5, 3)]:
			canvas.draw_circle(tip + offset, 1.4, Color("d4e9e1") * tint, true, -1, true)

static func material_texture(kind: String) -> Texture2D:
	match kind:
		"fiber", "butterfly_powder": return BUTTERFLY_POWDER
		"resin", "feather": return FEATHER
		"acorn": return ACORN
	return null

static func draw_material(canvas: CanvasItem, kind: String, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var texture := material_texture(kind)
	if texture:
		var span := Vector2.ONE * size
		canvas.draw_texture_rect(texture, Rect2(at - span * 0.5, span), false, tint)
	elif kind == "silk":
		var radius := size * .32
		for i in 3:
			var center := at+Vector2((i-1)*radius*.42,sin(float(i)*2)*radius*.17)
			canvas.draw_arc(center,radius*.78,.35,TAU-.25,20,Color("815e56")*tint,maxf(1.8,size*.12),true)
			canvas.draw_arc(center,radius*.78,.35,TAU-.25,20,Color("f4e4d8")*tint,maxf(1,size*.060),true)
