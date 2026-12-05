extends RefCounted

const BUTTERFLY: Texture2D = preload("res://art/honey-butterfly-poses.webp")
const HWAMEI: Texture2D = preload("res://art/honey-hwamei-poses.webp")
const BUTTERFLY_POWDER: Texture2D = preload("res://art/honey-butterfly-powder.webp")
const FEATHER: Texture2D = preload("res://art/honey-hwamei-feather.webp")
# The lifted and horizontal poses put the trailing wing tip at different points.
const LIFTED_WING_TIP := Vector2(-28, -18)
const DART_WING_TIP := Vector2(-38, -6)
const POLLEN_RELEASE := 0.20 # Fraction of the butterfly’s half-second departure.
const FRAME := Vector2(256, 192)

static func draw_guard(canvas: CanvasItem, region: String, state: String, tint := Color.WHITE, flee_progress := 0.0, wing_beat := 0.0) -> void:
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
	return null

static func draw_material(canvas: CanvasItem, kind: String, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var texture := material_texture(kind)
	if texture:
		var span := Vector2.ONE * size
		canvas.draw_texture_rect(texture, Rect2(at - span * 0.5, span), false, tint)
