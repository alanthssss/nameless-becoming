extends "res://region_game/view.gd"

const Beaver = preload("res://pond_beaver/beaver.gd")
const TrialArt = preload("res://pond_beaver/art.gd")
var chip_from := Vector2.ZERO
var chip_age := 1.0

func _process(delta: float) -> void:
	super._process(delta)
	if presentation_active: chip_age += delta

func _action_hint(action: String) -> String:
	return get_parent().action_label(action)

func _draw_home_bearing() -> void:
	pass # The practice flight ends at the sign; it does not open a courtyard.

func _draw_guard(guard) -> void:
	if guard is Beaver:
		TrialArt.draw_beaver(self,guard.position(),guard.facing(),guard.branch_tip(),guard.state,guard.ratio(),clock,guard.has_chip)
		draw_set_transform(_world_offset)
	else:
		super._draw_guard(guard)

func _draw_resource_feedback() -> void:
	var animal: Beaver = model.field.beaver
	if model.field.chip_ready():
		_field_note(animal.branch_tip()+Vector2(-25,-86),"%s  扇下木片" % _action_hint("pulse"),true)
	elif model.p.distance_to(animal.anchor)>155 or model.field.harvest_seconds>0 and collecting:
		super._draw_resource_feedback()
	if chip_age<0.43:
		var t := clampf(chip_age/0.43,0,1)
		var low := chip_from+Vector2(0,17)
		var at := chip_from.lerp(low,smoothstep(0,0.28,t))
		if t>0.28:
			var fly := smoothstep(0.28,1,t)
			at = low.lerp(model.p,fly)+Vector2(0,-sin(fly*PI)*15)
		TrialArt.draw_chip(self,at,lerpf(24,12,t))
		draw_set_transform(_world_offset)
