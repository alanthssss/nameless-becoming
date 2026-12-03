extends RefCounted
## One encounter belongs to one flower and one recoverable material slot.
const FLOWERS := [18,12,8,26,32,34]
const MOSQUITO := {"warn":0.7,"sweep":0.35,"recover":1.2,"flee":0.5}
const HWAMEI := {"warn":0.95,"sweep":0.50,"recover":1.65,"flee":0.5}
const Layout = preload("res://region_greybox/layout.gd")
var slot: int
var flower: int
var bird: bool
var anchor: Vector2
var perch: Vector2
var state := "perch"
var hp: int
var time := 0.0
var target: Vector2
var contacted := false
var flee_from := Vector2.ZERO
var flee_side := 1

func _init(index: int, violet: bool, field) -> void:
	slot = index
	flower = FLOWERS[index]
	bird = violet
	anchor = field.flowers[flower].p
	perch = Layout.move(field.layout,anchor,Vector2(-72,-48) if bird else Vector2(-38,-28),5) - anchor
	target = perch
	hp = max_hp()

func name_text() -> String: return "画眉" if bird else "小蚊"
func max_hp() -> int: return 4 if bird else 3
func notice() -> float: return 188.0 if bird else 165.0
func times() -> Dictionary: return HWAMEI if bird else MOSQUITO
func ratio() -> float: return time / float(times()[state]) if times().has(state) else 0.0
func direction() -> Vector2:
	var line := perch.direction_to(target)
	return Vector2.RIGHT if line.is_zero_approx() else line

func position() -> Vector2:
	var t := ratio()
	var offset := perch
	match state:
		"warn": offset -= direction()*sin(t*PI)*5.0
		"sweep": offset = perch.lerp(target,t)
		"recover": offset = target.lerp(perch,smoothstep(0.38,1.0,t))
		"flee","away": offset = flee_from + Vector2(flee_side*98.0,-62.0)*(t*(2.0-t) if state=="flee" else 1.0)
	return anchor+offset

func facing() -> float:
	if state in ["flee","away"]: return float(flee_side)
	var x := direction().x
	if state == "recover": x = -x
	return -1.0 if x < 0 else 1.0

func warn(field) -> void:
	var start := anchor+perch
	# A mosquito locks onto the bee. The bird crosses the flower and brakes beyond it.
	var aim: Vector2 = start.direction_to(anchor if bird else field.p)
	if aim.is_zero_approx(): aim = Vector2.RIGHT
	var reach := perch.length()+76.0 if bird else minf(start.distance_to(field.p)+15.0,notice()+perch.length())
	var end := start
	for n in range(1,ceili(reach/6.0)+1):
		var next := start+aim*minf(n*6.0,reach)
		if not Layout.walkable(field.layout,next,5): break
		end = next
	target = end-anchor
	time = 0
	contacted = false
	state = "warn"

func advance(field, previous: Vector2, landed: Vector2, dt: float, immune_at_start: float) -> void:
	var used := 0.0
	while used < dt-.000001:
		if state == "away": return
		if state == "perch":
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
		state = {"warn":"sweep","sweep":"recover","recover":"perch","flee":"away"}[state]

func hit(field, aim: Vector2, power: int) -> void:
	if hp <= 0: return
	var at := position()
	var counter := bird and state=="recover"
	var damage := mini(hp, power + (1 if counter else 0))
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
	return {"state":state,"hp":hp,"time":time,"target":target,"contacted":contacted,"flee_from":flee_from,"flee_side":flee_side}

func restore(data: Variant) -> bool:
	if not data is Dictionary or data.get("state") not in ["perch","warn","sweep","recover","flee","away"]: return false
	if not data.get("hp") is int or data.hp<0 or data.hp>max_hp() or (data.hp==0)!=(data.state in ["flee","away"]): return false
	if not (data.get("time") is float or data.get("time") is int) or not is_finite(data.time) or data.time<0: return false
	if times().has(data.state):
		if data.time>=times()[data.state]: return false
	elif data.time!=0: return false
	if not data.get("target") is Vector2 or not data.target.is_finite() or data.target.distance_to(perch)>notice()+perch.length()+1: return false
	if not data.get("flee_from") is Vector2 or not data.flee_from.is_finite() or data.flee_from.length()>290: return false
	if not data.get("contacted") is bool or not data.get("flee_side") is int or data.flee_side not in [-1,1]: return false
	for key in snapshot(): set(key,data[key])
	return true
