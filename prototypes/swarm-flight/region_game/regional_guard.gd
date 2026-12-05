extends RefCounted
## One encounter belongs to one flower and one recoverable material slot.
const FLOWERS := [18,12,8,26,32,34]
const BUTTERFLY := {"warn":0.7,"sweep":0.35,"recover":1.2,"flee":0.5}
const HWAMEI := {"warn":0.95,"sweep":0.50,"recover":1.65,"flee":0.5}
const Layout = preload("res://region_greybox/layout.gd")
var slot: int
var flower: int
var bird: bool
var species := "butterfly"
var shift := Vector2.ZERO
var silk_joint := Vector2.ZERO
var silk_line := 0
var lured := false
var delay_until := 0.0
var anchor: Vector2
var perch: Vector2
var state := "perch"
var hp: int
var time := 0.0
var target: Vector2
var flower_clock := 0.0
var contacted := false
var dodge_origin := Vector2.ZERO
var threatened := false
var dodged := false
var flee_from := Vector2.ZERO
var flee_side := 1

func _init(index: int, violet: bool, field) -> void:
	slot = index
	flower = FLOWERS[index]
	species = {"forest":"squirrel","hedge":"spider","violet":"bird"}.get(field.region,"butterfly")
	bird = violet
	if field.flower_bay and index==4:
		species="bird"
		bird=true
	anchor = field.flowers[flower].p
	perch = Layout.move(field.layout,anchor,Vector2(-72,-48) if bird else Vector2(-38,-28),5) - anchor
	target = perch
	silk_joint=anchor+Vector2(-65 if slot%2==0 else 65,-23)
	if species=="spider" and slot in [0,2]:
		silk_joint=Vector2(field.flowers[18].p).lerp(field.flowers[8].p,.5)+Vector2(0,-40)
	hp = max_hp()

func name_text() -> String: return {"bird":"画眉","butterfly":"蝴蝶","spider":"蜘蛛","squirrel":"松鼠"}[species]
func material_kind() -> String: return {"bird":"resin","butterfly":"fiber","spider":"silk","squirrel":"acorn"}[species]
func max_hp() -> int: return 4 if bird else 3
func notice() -> float: return 188.0 if bird else 165.0
func times() -> Dictionary: return HWAMEI if bird else BUTTERFLY
func ratio() -> float: return time / float(times()[state]) if times().has(state) else 0.0
func direction() -> Vector2:
	var line := perch.direction_to(target)
	return Vector2.RIGHT if line.is_zero_approx() else line

func position() -> Vector2:
	var t := ratio()
	var offset := perch
	match state:
		"perch":
			if species=="butterfly": offset += _flutter(flower_clock)
		"warn":
			offset -= direction()*sin(t*PI)*5.0
			if species=="butterfly": offset += _flutter(flower_clock - time) * (1.0 - smoothstep(0, 1, t))
		"sweep": offset = perch.lerp(target,t)
		"recover":
			var progress := smoothstep(0.38,1.0,t)
			offset = target.lerp(perch,progress)
			if species=="butterfly":
				offset += direction().orthogonal()*sin(t*PI)*12.0 + _flutter(flower_clock)*progress
		"flee","away": return flee_position(t if state=="flee" else 1.0)
	return anchor+shift+offset

func _flutter(at_time: float) -> Vector2:
	# A small figure eight over the flower. The field clock also resumes this pose on load.
	var phase := at_time * (2.0 + 0.11*slot)
	return Vector2(sin(phase)*14.0, sin(2.0*phase)*6.0)

func flee_position(progress: float) -> Vector2:
	var offset := Vector2(flee_side * 98.0, -62.0) * (progress * (2.0 - progress))
	if not bird: offset.y -= sin(PI*progress)*11.0
	return anchor + flee_from + offset

func facing() -> float:
	if state in ["flee","away"]: return float(flee_side)
	var x := direction().x
	if state == "recover": x = -x
	return -1.0 if x < 0 else 1.0

func warn(field) -> void:
	var start := anchor+shift+perch
	# The butterfly veers across the bee’s approach. The bird crosses the flower and brakes beyond it.
	var aim: Vector2 = start.direction_to(anchor if bird else field.p)
	if aim.is_zero_approx(): aim = Vector2.RIGHT
	var reach := perch.length()+76.0 if bird else minf(start.distance_to(field.p)+15.0,notice()+perch.length())
	var end := start
	for n in range(1,ceili(reach/6.0)+1):
		var next := start+aim*minf(n*6.0,reach)
		if not Layout.walkable(field.layout,next,5): break
		end = next
	target = end-anchor-shift
	dodge_origin = field.p
	threatened = Layout.segment_distance(field.p,start,end) <= field.BODY + (10 if bird else 4)
	dodged = false
	time = 0
	contacted = false
	state = "warn"
	field.skills.guard_phase(field,self,"perch")

func advance(field, previous: Vector2, landed: Vector2, dt: float, immune_at_start: float) -> void:
	flower_clock = field.elapsed
	var used := 0.0
	while used < dt-.000001:
		if state == "away": return
		if state == "perch":
			if field.elapsed<delay_until: return
			if field.flowers[flower].stock>0 and landed.distance_to(anchor)<=notice() and field.clear_line(position(),landed):
				warn(field)
			return
		var duration := float(times()[state])
		var slice := minf(dt-used,duration-time)
		var start := position()
		time += slice
		if state=="sweep" and not contacted and used+slice>immune_at_start:
			var begin := maxf(used,immune_at_start)
			var finish := used+slice
			var end := position()
			var guard_start := start.lerp(end,(begin-used)/slice)
			var bee_start := previous.lerp(landed,begin/dt)
			var bee_end := previous.lerp(landed,finish/dt)
			if Layout.segment_distance(Vector2.ZERO,bee_start-guard_start,bee_end-end) <= field.BODY+(10 if bird else 4):
				contacted = true
				field.guard_contact(self)
		used += slice
		if time+.000001 < duration: return
		time = 0
		if state == "sweep" and threatened and not contacted and immune_at_start == 0.0:
			dodged = absf(direction().cross(landed - dodge_origin)) >= 22.0
		var old_state:=state
		state = {"warn":"sweep","sweep":"recover","recover":"perch","flee":"away"}[state]
		if species=="spider" and state=="recover": silk_line=1-silk_line
		field.skills.guard_phase(field,self,old_state)

func nudge(field, offset: Vector2) -> void:
	if offset.is_zero_approx(): return
	var next: Vector2=Layout.move(field.layout,position(),offset,6)-position()
	shift=(shift+next).limit_length(72.0)

func web_joint() -> Vector2:
	return silk_joint

func pull_silk(field, joint: Vector2) -> void:
	lured=true
	nudge(field,position().direction_to(joint)*36)
	state="recover"
	time=0.0
	silk_line=1-silk_line
	field.skills.guard_phase(field,self,"perch")

func hit(field, aim: Vector2, power: int, bonus := 0) -> void:
	if hp <= 0: return
	var at := position()
	var counter := bird and state=="recover"
	var damage := mini(hp, power + bonus + (1 if counter else 0))
	hp -= damage
	var event: Dictionary = field.guard_event("guard_hit",self,at)
	event.power = power
	event.damage = damage
	event.counter = counter
	event.guard_slot = slot
	if hp>0:
		if state=="perch": warn(field)
		field.last_action = "振翅击中"+name_text()
		return
	state = "flee"
	time = 0
	flee_from = at-anchor
	flee_side = -1 if aim.x<0 else 1
	field.guard_event("guard_defeated",self,at)
	field.take_material(slot,at)

func snapshot() -> Dictionary:
	return {"shift":shift,"lured":lured,"silk_line":silk_line,"delay_until":delay_until,"dodge_origin":dodge_origin,"threatened":threatened,"dodged":dodged,"state":state,"hp":hp,"time":time,"target":target,"contacted":contacted,"flee_from":flee_from,"flee_side":flee_side}

func restore(data: Variant) -> bool:
	if not data is Dictionary or data.get("state") not in ["perch","warn","sweep","recover","flee","away"]: return false
	if not data.get("hp") is int or data.hp<0 or data.hp>max_hp() or (data.hp==0)!=(data.state in ["flee","away"]): return false
	if not (data.get("time") is float or data.get("time") is int) or not is_finite(data.time) or data.time<0: return false
	if times().has(data.state):
		if data.time>=times()[data.state]: return false
	elif data.time!=0: return false
	if not data.get("target") is Vector2 or not data.target.is_finite() or data.target.distance_to(perch)>notice()+perch.length()+1: return false
	if not data.get("shift",Vector2.ZERO) is Vector2 or not Vector2(data.get("shift",Vector2.ZERO)).is_finite() or Vector2(data.get("shift",Vector2.ZERO)).length()>72.01: return false
	if not data.get("flee_from") is Vector2 or not data.flee_from.is_finite() or data.flee_from.length()>290+Vector2(data.get("shift",Vector2.ZERO)).length(): return false
	if not data.get("contacted") is bool or not data.get("flee_side") is int or data.flee_side not in [-1,1]: return false
	if not data.get("dodge_origin",Vector2.ZERO) is Vector2 or not Vector2(data.get("dodge_origin",Vector2.ZERO)).is_finite(): return false
	if not data.get("threatened",false) is bool or not data.get("dodged",false) is bool: return false
	if data.get("silk_line",0) not in [0,1] or not data.get("lured",false) is bool: return false
	if not (data.get("delay_until",0.0) is int or data.get("delay_until",0.0) is float) or not is_finite(float(data.get("delay_until",0.0))): return false
	for key in snapshot():
		if data.has(key): set(key,data[key])
	return true
