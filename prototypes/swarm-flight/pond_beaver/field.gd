extends "res://region_game/field.gd"

const Beaver = preload("res://pond_beaver/beaver.gd")
const BEAVER_SLOT := 2
var beaver: Beaver
var woodchips := 0

func configure_trial() -> void:
	configure("pond",0,1)
	var flower := flowers[Guard.FLOWERS[BEAVER_SLOT]]
	flower.p = Beaver.shore(Beaver.FLOWER_PROOF)
	beaver = Beaver.new(BEAVER_SLOT,false,self)
	guards[BEAVER_SLOT] = beaver
	p = flower.p+Vector2(110,-120)
	face = Vector2.DOWN
	departed = true
	woodchips = 0

func in_pulse_range(guard: Guard) -> bool:
	# The stroke addresses the loose shaving at the branch tip, never the animal.
	return guard != beaver and super.in_pulse_range(guard)

func chip_ready() -> bool:
	return beaver.has_chip and beaver.state=="open" and pulse_left<=0 and energy>2 and not charging and burst_left<=0 and p.distance_to(beaver.branch_tip())<=stats.pulse_radius() and clear_line(p,beaver.branch_tip())

func _pulse(aim: Vector2) -> void:
	if not chip_ready():
		super._pulse(aim)
		return
	var tip := beaver.branch_tip()
	var toward := p.direction_to(tip)
	var direction := toward if aim.is_zero_approx() else aim.normalized()
	if not toward.is_zero_approx() and toward.dot(direction)<0.5:
		super._pulse(aim)
		return
	if direction.is_zero_approx(): direction = face
	face = direction
	energy -= 2.0
	pulse_left = 0.55
	pulse_flash = 0.18
	_beat_shown = true
	beaver.drop_shaving()
	woodchips += 1
	var event := guard_event("guard_hit",beaver,tip)
	event.merge({"power":1,"damage":0,"counter":false,"guard_slot":BEAVER_SLOT})
	_event("woodchip",-1)
	events[-1].world_target = tip
	last_action = "木片已入包 +1"
