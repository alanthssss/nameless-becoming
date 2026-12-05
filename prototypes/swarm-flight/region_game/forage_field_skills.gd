extends "res://region_game/field_skill_ranks.gd"
var pursuit := -1
var pursuit_until := 0.0
var pursuit_started := 0.0
var pursuit_source := -1
var pursuit_origin := Vector2.ZERO
var pursuit_dir := Vector2.RIGHT
var focus_extended := false
var seam_prizes := 0
var fruit_prizes := 0
var silk_prize := false
var saving_used := false
var firstmark_used := false
var guard_history := {}
var wind_marks := {}
var straight_since := 0.0
var move_heading := Vector2.RIGHT
var current_motion := Vector2.ZERO
var before_motion := Vector2.ZERO
var was_moving := false
var braking := false
var known_attacks := 0
var new_enemy_hints := 0

func tick_forage(field) -> void:
	if field.v.length()<40 or move_heading.dot(field.face)<.97: straight_since=field.elapsed
	move_heading=field.face
	if pursuit>=0:
		var g=field.guards[pursuit]
		if not focus_extended and amount("forage_focus")>0 and field.v.length()>40 and field.face.dot(field.p.direction_to(g.position()))>.8 and field.clear_line(field.p,g.position()):
			pursuit_until+=amount("forage_focus")
			focus_extended=true
		if field.elapsed>pursuit_until or g.hp<=0: pursuit=-1
	wind_marks.clear()
	if tier("resin_pull")==0 and tier("forage_return")==0: return
	for g in field.guards:
		if not field.materials[g.slot].enabled or g.state not in ["warn","sweep"]: continue
		var side:=absf(rad_to_deg(field.face.angle_to(field.p.direction_to(g.position()))))
		var observation: bool=field.v.length()<12 or (amount("forage_glance")>0 and side<=amount("forage_glance"))
		if (observation and wind_marks.size()<tier("resin_pull") and field.p.distance_to(g.position())<280 and field.clear_line(field.p,g.position())) or (g.species=="butterfly" and previous_region() in ["forest","hedge"] and int(context.get("last_defeated",0))>0 and known_attacks<=amount("forage_return")):
			wind_marks[g.slot]=true

func remember_motion(motion: Vector2) -> void:
	if motion.length_squared()>.1:
		braking=not was_moving and motion.dot(before_motion)<-.5
		before_motion=motion.normalized()
		was_moving=true
	else:
		was_moving=false
		braking=false
	current_motion=motion

func history(g) -> Dictionary:
	if not guard_history.has(g.slot): guard_history[g.slot]={}
	return guard_history[g.slot]

func guard_phase(field, g, previous: String) -> void:
	var state:=history(g)
	if g.state=="warn":
		known_attacks+=1
		state.window_hit=false
	if g.state=="recover":
		state.window_hit=false
		if g.dodged and not firstmark_used and tier("forage_firstmark") and g.species==context.get("guard_kind",""):
			pursuit=g.slot
			pursuit_until=field.elapsed+amount("forage_firstmark")
			pursuit_source=-1
			firstmark_used=true
		if g.species=="spider":
			state.web_echo=field.elapsed+amount("forage_shiver") if state.get("previous_line",-1)!=g.silk_line else 0.0
			state.previous_line=g.silk_line
		if g.species in ["squirrel","spider"] and previous_region() in ["pond","violet"] and context.get("last_counter",false) and new_enemy_hints<amount("forage_carrylesson"):
			state.hint_until=field.elapsed+.45
			new_enemy_hints+=1
	if previous=="recover": state.window_hit=false

func identify(field,aim: Vector2,charged: bool) -> Array:
	var dir: Vector2=field.face if aim.is_zero_approx() or not aim.is_finite() else aim.normalized()
	var choices: Array=[]
	var left:=false
	var right:=false
	for g in field.guards:
		if not field.materials[g.slot].enabled or g.hp<=0 or not field.clear_line(field.p,g.position()): continue
		var displacement: Vector2=g.position()-field.p
		var distance:=displacement.length()
		var angle:=rad_to_deg(dir.angle_to(displacement))
		var reach: float=field.stats.pulse_radius()
		if not charged and absf(angle)<=12 and field.elapsed-straight_since>.28: reach+=amount("forage_steady")
		var line_extra:=amount("forage_lineup") if charged else 0.0
		if distance>reach+line_extra or absf(angle)>60+(amount("forage_spread") if charged and field.v.length()<15 else 0.0): continue
		choices.append({"guard":g,"gap":distance,"angle":angle,"extra":distance>reach})
		if distance<=reach:
			left=left or angle<0
			right=right or angle>0
	var nearest:=INF
	for c in choices:
		if not c.extra and absf(c.angle)<=60: nearest=minf(nearest,c.gap)
	var result: Array=[]
	for c in choices:
		if absf(c.angle)>60 and not (left and right): continue
		if c.extra:
			var behind:=false
			for lead in choices:
				if not lead.extra and lead.gap<c.gap and absf(lead.angle-c.angle)<12: behind=true
			if not behind: continue
		var weight: float=c.gap
		if charged and tier("forage_choosepair") and absf(c.angle)<=amount("forage_choosepair"):
			weight-=1000
		elif not charged and amount("forage_choose")>0 and c.gap<=nearest+amount("forage_choose"): weight=absf(c.angle)
		result.append({"g":c.guard,"weight":weight})
	result.sort_custom(func(a,b):return a.weight<b.weight)
	return result.map(func(c):return c.g)

func forage_action(field, id: String) -> bool:
	for g in field.guards:
		if not field.materials[g.slot].enabled or g.hp<=0: continue
		var dir: Vector2=field.p.direction_to(g.position())
		var gap: float=field.p.distance_to(g.position())
		if id=="forage_feint" and g.state=="warn" and gap<g.notice()+45 and field.face.dot(dir)>.65:
			g.warn(field)
			return true
		if id=="forage_silk" and g.species=="spider":
			var joint: Vector2=g.web_joint()
			var distance: float=field.p.distance_to(joint)
			if distance>110+amount("forage_webrange") or field.face.dot(field.p.direction_to(joint))<.75 or not field.clear_line(field.p,joint): continue
			g.pull_silk(field,joint)
			var tip: Vector2=field.p+field.face*distance
			if tier("forage_crossweb") and tip.distance_to(joint)<=amount("forage_crossweb"):
				for other in field.guards:
					if other!=g and other.species=="spider" and other.hp>0 and other.web_joint().distance_to(joint)<=8:
						other.pull_silk(field,joint)
			return true
	return false

func hit_guard(field,g,dir: Vector2,power: int, direct: bool) -> void:
	var state:=history(g)
	var at: Vector2=g.position()
	var side:=1 if field.p.x>=g.anchor.x else -1
	var recovered: bool=g.state=="recover"
	var marked: bool=pursuit==g.slot and field.elapsed<=pursuit_until
	var aimed: bool=direct and dir.dot(field.p.direction_to(at))>.9 and field.elapsed>pursuit_started+.1
	var extra:=0
	if marked and aimed:
		extra+=1
		if tier("forage_pairhunt") and pursuit_source>=0 and field.p.distance_to(pursuit_origin)>=18 and absf(dir.angle_to(pursuit_dir))>.08 and field.region in ["pond","violet"] and field.elapsed-pursuit_started<=amount("forage_pairhunt"):
			g.nudge(field,dir*18.0)
			results.pairhunt=true
		pursuit=-1
	if g.dodged and recovered and absf(dir.dot(g.direction()))<.75 and g.time<=amount("forage_cross") and not bool(state.get("window_hit",false)) and amount("forage_cross")>0:
		extra+=1
		state.window_hit=true
	if g.species=="squirrel" and recovered and state.get("side",0)!=side and not state.get("window_hit",false) and g.time<=amount("forage_grip") and amount("forage_grip")>0:
		extra+=1
		state.window_hit=true
	if g.species=="spider" and recovered and absf(dir.y)>.25 and not state.get("window_hit",false) and g.time<=amount("forage_webslack") and amount("forage_webslack")>0:
		extra+=1
		state.window_hit=true
	var frameside: bool=state.get("side",0)==-side
	if g.species=="squirrel" and frameside:
		if tier("forage_acorn"):
			state.opened=true
			g.state="recover"
			g.time=0.0
		if amount("forage_bark")>0 and field.elapsed-float(state.get("last_hit",-100.0))<=amount("forage_bark"):
			g.target=g.perch+Vector2(-side*24.0,0)
	var bonus_fruit: bool=g.species=="squirrel" and state.get("opened",false) and frameside and fruit_prizes<amount("forage_acornmore")
	var bonus_silk: bool=g.species=="spider" and g.lured and recovered and absf(dir.y)>.25 and g.time<=amount("forage_silkmore") and amount("forage_silkmore")>0 and not silk_prize
	var bonus_chase: bool=marked and aimed and recovered and seam_prizes<tier("split_seam")
	var dodge: bool=g.dodged and recovered
	if recovered: results.counter=true
	state.side=side
	state.last_hit=field.elapsed
	if braking and amount("forage_brake")>0: field.v*=amount("forage_brake")*.01
	g.hit(field,dir,power,extra)
	if g.hp>0:
		var offset: Vector2=at-g.anchor
		if (at-field.p).dot(offset)>0 and field.p.distance_to(g.anchor)<offset.length(): g.nudge(field,dir*amount("forage_nudge"))
		if field.region=="pond" and absf(rad_to_deg(dir.angle()))<=amount("forage_rimbeat") and amount("forage_rimbeat")>0 and absf(field.p.y-field.layout.nodes[1].p.y)>90: g.nudge(field,Vector2.RIGHT*15)
		if g.species=="squirrel" and dir.dot(at.direction_to(g.anchor))>.75: g.nudge(field,dir*amount("forage_knock"))
		if g.species=="spider" and dir.dot(at.direction_to(g.anchor))<0: g.delay_until=field.elapsed+amount("forage_clearbed")
	else:
		results.defeated+=1
		if bonus_chase or bonus_fruit or bonus_silk:
			field.material_count+=1
			field._event("material_picked",g.slot)
			field.events[-1].world_target=at
			field.events[-1].material_kind=g.material_kind()
			if bonus_chase: seam_prizes+=1
			if bonus_fruit: fruit_prizes+=1
			if bonus_silk: silk_prize=true
		if dodge and not saving_used and field.energy<field.max_energy()*amount("forage_savebeat")*.01 and field.p.distance_to(field.layout.nodes[0].p)<400:
			field.energy=minf(field.max_energy(),field.energy+2)
			saving_used=true
		if tier("catch_net")>0: chase(field,g)
	if g.bird and dodge and current_motion.dot(dir)<-.4: field.p=field.Layout.move(field.layout,field.p,-dir*amount("forage_birdturn"),field.BODY)

func chase(field,g) -> void:
	var nearest:=INF
	pursuit=-1
	for other in field.guards:
		if other==g or not field.materials[other.slot].enabled or other.hp<=0 or not field.clear_line(field.p,other.position()): continue
		var gap: float=field.p.distance_to(other.position())
		if gap>420: continue
		if other.species!=g.species and gap<=amount("forage_mix"): gap-=500
		if gap<nearest:
			nearest=gap
			pursuit=other.slot
	pursuit_source=g.slot
	pursuit_origin=field.p
	pursuit_dir=field.face
	pursuit_started=field.elapsed
	pursuit_until=field.elapsed+(4 if tier("catch_net")==2 else 2)
	focus_extended=false
