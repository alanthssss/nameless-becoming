extends RefCounted

const ANIMAL: Texture2D = preload("res://pond_beaver/beaver.webp")
const CHIP: Texture2D = preload("res://pond_beaver/wood-chip.webp")

static func draw_beaver(canvas: Node2D, center: Vector2, facing: float, branch_tip: Vector2,
		phase: String, progress: float, clock: float, has_chip: bool) -> void:
	var swimming := phase in ["swim", "leave"]
	var beat := sin(clock * (6.4 if swimming else 3.4))
	var muzzle := center + Vector2(facing * 40.0, -4.0)
	var bob := beat * (1.8 if swimming else 0.7)
	var span := Vector2(128 * lerpf(0.38, 1.0, absf(facing)), 48 + bob)
	# Anchor the texture at the mouth so the stem stays in the teeth as the back rises.
	var nose := Vector2(0.5 + 0.42 * facing, 0.49)
	var corner := muzzle - span * nose
	for side in [-1.0, 1.0]:
		var points := PackedVector2Array()
		for i in range(11):
			var t := float(i) / 10.0
			points.append(center + Vector2((-24 - 58*t)*facing, 5 + side*(8 + 10*t) + sin(clock*4 - 5*t)*2))
		canvas.draw_polyline(points, Color(0.76, 0.86, 0.62, 0.32 if swimming else 0.13), 1.5, true)
	var quad := PackedVector2Array([corner, corner + Vector2(span.x, 0), corner + span, corner + Vector2(0, span.y)])
	# At the end of the turn each broadside folds into a short foreshortened silhouette.
	var right_mix := smoothstep(-0.18, 0.18, facing)
	if right_mix < 1.0:
		_draw_profile(canvas, quad, 1.0, 1.0 - right_mix)
	if right_mix > 0.0:
		_draw_profile(canvas, quad, 0.0, right_mix)

	var axis := branch_tip - muzzle
	var normal := axis.normalized().orthogonal() * facing
	var middle := muzzle + axis*0.5 + normal*3
	var fork := muzzle + axis*0.70 + normal*2
	var strand := PackedVector2Array([muzzle, middle, fork, branch_tip])
	canvas.draw_polyline(strand, Color("61452e"), 5.0, true)
	canvas.draw_polyline(strand, Color("ac8355"), 2.2, true)
	var shoot := fork + axis*0.18 + normal*12
	canvas.draw_line(fork, shoot, Color("725b39"), 2.3, true)
	var leaf := PackedVector2Array([shoot-normal*2, shoot+normal*2+axis*0.055, shoot+normal*4+axis*0.115, shoot+normal*0.8+axis*0.07])
	canvas.draw_colored_polygon(leaf, Color("83964f"))
	if has_chip:
		var lifted := sin(clampf(progress, 0, 1) * PI) * 2.0 if phase == "open" else 0.0
		var at := branch_tip + Vector2(0, -lifted)
		if phase == "open":
			canvas.draw_arc(at, 12 + lifted, -2.3, -0.8, 12, Color("fff4b7c8"), 1.8, true)
		draw_chip(canvas, at, 25.0 if phase == "open" else 17.0)

static func _draw_profile(canvas: CanvasItem, quad: PackedVector2Array, left_u: float, opacity: float) -> void:
	var right_u := 1.0 - left_u
	var uv := PackedVector2Array([Vector2(left_u,0), Vector2(right_u,0), Vector2(right_u,1), Vector2(left_u,1)])
	canvas.draw_polygon(quad, PackedColorArray([Color(1,1,1,opacity)]), uv, ANIMAL)

static func draw_chip(canvas: CanvasItem, at: Vector2, size: float) -> void:
	var span := Vector2(size, size * CHIP.get_height()/float(CHIP.get_width()))
	canvas.draw_texture_rect(CHIP, Rect2(at - span*0.5, span), false)
