extends "res://region_game/field.gd"
## The isolated terrain study has one authored seed head in its reed bay.
func _supply(dt: float) -> void:
	var head := materials[0]
	if not head.dropped: _advance_life(head,dt*.5 if head.phase in ["empty","bud"] else dt,true)
	super._supply(dt)

func _pulse(aim: Vector2) -> void:
	if pulse_left>0 or energy<=2: return
	var head := materials[0]
	var direction := face if aim.is_zero_approx() else aim.normalized()
	var offset: Vector2 = head.anchor-p
	if head.dropped or not available(head) or offset.length()>stats.pulse_radius(): return
	if not offset.is_zero_approx() and direction.dot(offset.normalized())<.5: return
	if not clear_line(p,head.anchor): return
	energy -= 2
	face = direction
	pulse_left = .55
	pulse_flash = .18
	_event("material_hit",0)
	head.dropped = true
	head.phase = "fading"
	head.phase_time = 0.0
	head.phase_duration = DROP_SECONDS
	head.p = Layout.move(layout,head.anchor,direction*DROP_DRIFT,5)
	_event("material_dropped",0)
