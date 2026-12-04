extends "res://region_game/regional_guard.gd"
## Registered points on the existing 700 × 405 pond illustration.
const Map = preload("res://region_game/layout.gd")
const FLOWER_PROOF := Vector2(204,236)
const TIMING := {"swim":2.8,"warn":0.8,"sweep":0.68,"open":2.4,"leave":5.25}
const NEXT := {"swim":"warn","warn":"sweep","sweep":"open","open":"leave","leave":"swim"}
const SHAFT := 111.0
const ENTRY := Vector2(144,265)
const BANK := Vector2(194,262)
# A continuous return through deeper water, finishing at the first swimming stroke.
const RETURN_CURVES := [
	[BANK,Vector2(214,262),Vector2(232,270),Vector2(232,279)],
	[Vector2(232,279),Vector2(232,292),Vector2(169,298),Vector2(153,288)],
	[Vector2(153,288),Vector2(137,278),Vector2(124,265),ENTRY]
]
var leave_angle := -1.57
var has_chip := true

static func shore(point: Vector2) -> Vector2:
	return Map.PLATE.position + point / Vector2(700,405) * Map.PLATE.size

func _init(index: int, violet: bool, field) -> void:
	super(index,violet,field)
	state = "swim"
	hp = 1

func name_text() -> String: return "河狸"
func ratio() -> float: return clampf(time / float(TIMING[state]),0,1)

func position() -> Vector2:
	var t := ratio()
	if state == "swim":
		var u := smoothstep(0,1,t)
		return shore(ENTRY.lerp(BANK,u)) + Vector2(0,sin(u*PI)*8.0)
	if state == "leave":
		var progress := _return_progress(t)
		if progress>=3.0: return shore(ENTRY)
		var index := floori(progress)
		var arc: Array = RETURN_CURVES[index]
		return shore(Vector2(arc[0]).bezier_interpolate(arc[1],arc[2],arc[3],progress-index))
	return shore(BANK)

func _return_progress(t: float) -> float:
	# Ease out from the held branch, then straighten before joining the next pass.
	const RAMP := 0.14
	var u := t-RAMP/2.0
	if t<RAMP: u = t*t/(2.0*RAMP)
	elif t>1.0-RAMP: u = (1.0-RAMP)-pow(1.0-t,2)/(2.0*RAMP)
	return clampf(u/(1.0-RAMP),0,1)*RETURN_CURVES.size()

func facing() -> float:
	if state!="leave": return 1.0
	var progress := _return_progress(ratio())
	# The animal yaws over several strokes rather than flipping as velocity.x crosses zero.
	return 1.0-2.0*smoothstep(0.62,1.4,progress)+2.0*smoothstep(2.53,2.99,progress)

func muzzle() -> Vector2:
	return position()+Vector2(40.0*facing(),-4)

func branch_tip() -> Vector2:
	var angle := _branch_angle()
	var offset := Vector2.from_angle(angle)*SHAFT
	return muzzle()+Vector2(offset.x*facing(),offset.y)

func _branch_angle() -> float:
	var t := ratio()
	var angle := -0.56
	match state:
		"warn": angle = lerpf(-0.56,0.12,smoothstep(0,1,t))
		"sweep": angle = lerpf(0.12,-1.57,smoothstep(0,1,t))
		"open": angle = -1.57 + sin(t*TAU)*0.022
		"leave": angle = lerpf(leave_angle,-0.56,smoothstep(0,0.16,t))
	return angle

func drop_shaving() -> void:
	has_chip = false
	turn_away()

func turn_away() -> void:
	leave_angle = _branch_angle()
	state = "leave"
	time = 0.0
	contacted = false

func direction() -> Vector2: return Vector2(0,-1)

func advance(field, previous: Vector2, landed: Vector2, dt: float, immune_at_start: float) -> void:
	var used := 0.0
	while used<dt-0.000001:
		var duration := float(TIMING[state])
		var slice := minf(dt-used,duration-time)
		# Check the moving branch along its arc, even on a long simulation tick.
		var pieces := maxi(1,ceili(slice/0.012))
		for index in pieces:
			time += slice/pieces
			var bee := previous.lerp(landed,(used+(index+1)*slice/pieces)/dt)
			if state=="sweep" and not contacted and used+(index+1)*slice/pieces>=immune_at_start:
				if Layout.segment_distance(bee,muzzle(),branch_tip()) <= field.BODY+7.0:
					contacted = true
					field.guard_contact(self)
		used += slice
		if time+0.000001<duration: return
		if state=="open":
			turn_away()
		else:
			time = 0
			contacted = false
			state = NEXT[state]
