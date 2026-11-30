extends RefCounted

const FLIGHT: Texture2D = preload("res://art/honey-field-guard-poses.webp")
const WING_SCALE: Texture2D = preload("res://art/honey-wing-scale.webp")
const FEATHER: Texture2D = preload("res://art/honey-hwamei-feather.webp")
const FRAME := Vector2(256, 192)

static func draw_guard(canvas: CanvasItem, region: String, state: String, tint := Color.WHITE) -> void:
	var bird := region == "meadow"
	var dart := state == "warn" or state == "sweep"
	var source := Rect2(Vector2(int(dart), int(bird)) * FRAME, FRAME)
	var span := Vector2(108, 81) if bird else Vector2(76, 57)
	canvas.draw_texture_rect_region(FLIGHT, Rect2(-span * 0.5, span), source, tint)

static func material_texture(kind: String) -> Texture2D:
	match kind:
		"fiber", "wing_scale": return WING_SCALE
		"resin", "feather": return FEATHER
	return null

static func draw_material(canvas: CanvasItem, kind: String, at: Vector2, size: float, tint := Color.WHITE) -> void:
	var texture := material_texture(kind)
	if texture:
		var span := Vector2.ONE * size
		canvas.draw_texture_rect(texture, Rect2(at - span * 0.5, span), false, tint)
