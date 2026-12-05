extends SceneTree
const M=preload("res://region_game/model.gd")
const Atlas=preload("res://region_game/four_gardens_catalog.gd")
var checks:=0
var fails:=0
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL "+label)
		fails+=1

func fixture(abilities: Dictionary):
	var m=M.new()
	m.completed=true
	m.owned.assign(["wings1","wings2","forest_gate","hedge_gate","banquet_board"])
	for id in abilities:
		for i in int(abilities[id]): m.owned.append(Atlas.cell(id).ranks[i].id)
	return m

func depart(m,area: String) -> void:
	m.p=m.HUB_DEPART
	check(m.transition_to(area),"depart "+area)

func fly(m,at: Vector2,rad:=18.0) -> bool:
	for i in 800:
		if m.at_home() or m.field.phase!="active":return false
		if m.field.p.distance_to(at)<rad: return true
		m.step(.04,m.field.p.direction_to(at),false,false)
	return false

func place(m,p: Vector2,v:=Vector2.ZERO,face:=Vector2.RIGHT) -> void:
	m.field.p=p
	m.field.v=v
	m.field.face=face
	m._sync_field()

func sign_test() -> void:
	for level in [1,2,3]:
		var m=fixture({"flight_signchain":level})
		depart(m,"pond")
		var book=m.garden_practice
		var positions: Array=[book.points.near,book.points.fork,book.points.side]
		for i in 3:
			check(fly(m,positions[i]),"fly to real wind junction")
			var mark: String=["near","fork","side"][i]
			var action: String="sign/"+mark
			check((book.perform(m,action)!="")==(i<level),"per-area sign count "+str(level)+"/"+str(i))
		check(book.memory.signs.pond.size()==level,"distinct wind signs persist")
		check(fly(m,book.points.fork) and fly(m,book.points.near) and fly(m,book.points.entry,40),"fly home between gardens")
		check(m.transition_to("hub"),"dock pond")
		depart(m,"forest")
		check(not book.memory.signs.has("forest"),"pond memory cannot mark the forest automatically")
		var recovered=book.get_script().new()
		check(recovered.restore(JSON.parse_string(JSON.stringify(book.snapshot()))) and recovered.memory.signs.pond.size()==level,"cold sign memory")

func brake(level: int) -> Array:
	var m=fixture({"flight_airbrake":level})
	depart(m,"pond")
	var f=m.field
	var spot: Vector2=m.garden_practice.points.near
	place(m,spot,f.SPEED*Vector2.RIGHT)
	var start: Vector2=f.p
	var elapsed:=0.0
	for i in 70:
		m.step(.01,Vector2.LEFT if i==0 else Vector2.ZERO,false,false)
		elapsed+=.01
		if f.v.length()<.1: break
	return [elapsed,start.distance_to(f.p)]

func energy_test() -> void:
	var m=fixture({"flight_sparebeat":3,"flight_leafreserve":2,"perch":2})
	var book=m.garden_practice
	check(book.perform(m,"reserve")!="","player chooses reserve before leaving")
	depart(m,"pond")
	var f=m.field
	check(is_equal_approx(f.energy+book.trip.reserved,m.max_energy()) and book.trip.reserved==7,"stored reserve comes out of starting stamina")
	check(book.perform(m,"release")=="","cannot release at departure")
	check(fly(m,book.points.leaf_b),"fly to second leaf")
	for i in 10:m.step(.04,Vector2.ZERO,false,false)
	var before: float=f.energy
	check(book.perform(m,"dew/leaf_b")!="" and is_equal_approx(before-f.energy,8),"second leaf stores exactly eight")
	check(book.perform(m,"dew/leaf_b")=="","cannot withdraw by pressing twice")
	check(fly(m,book.points.far),"far end before return")
	check(fly(m,book.points.leaf_b),"return to same leaf")
	for i in 10:m.step(.04,Vector2.ZERO,false,false)
	before=f.energy
	check(book.perform(m,"dew/leaf_b")!="" and is_equal_approx(f.energy-before,8),"same-leaf return restores actual balance")
	check(book.perform(m,"dew/leaf_b")=="","withdrawal cannot repeat")
	before=f.energy
	check(book.perform(m,"release")!="" and is_equal_approx(f.energy-before,7),"release retained reserve once")
	check(book.perform(m,"release")=="","reserve fully spent")
	var old: float=f.energy
	for i in 12:m.step(.04,Vector2.ZERO,false,false)
	check(f.energy<=old+12.0 and f.energy<=f.max_energy(),"rest does not exceed cap")

func home_test() -> void:
	var m=fixture({"flight_ringreturn":2,"homewind":1})
	var book=m.garden_practice
	depart(m,"pond")
	check(book.trip.route.is_empty(),"no automatic return proof route")
	for id in ["near","fork","far","fork","near","entry"]: check(fly(m,book.points[id]),"learn landmark "+id)
	check(m.transition_to("hub") and m.garden_proofs.is_empty(),"unchosen route awards no proof")
	check(book.perform(m,"route/pond/fork,near")!="","explicitly select a familiar region and two landmarks")
	depart(m,"pond")
	check(book.trip.route==["fork","near"] and book.memory.selected.is_empty(),"plan binds once to the chosen trip")
	var target: Dictionary=m.field.flowers[0]
	check(fly(m,target.p,24),"flight to live flower")
	for i in 80: m.step(.04,Vector2.ZERO,true,false)
	check(m.cargo_total()>0,"carry real hand-harvested nectar")
	var midway=book.get_script().new()
	check(midway.restore(JSON.parse_string(JSON.stringify(book.snapshot()))) and midway.trip.route==["fork","near"],"explicit route survives mid-flight cold restart")
	m.garden_practice=midway
	book=midway
	book._rebuild(m)
	for id in ["near","fork","far","fork","near"]:
		check(fly(m,book.points[id]),"route with nectar "+id)
	check(book.trip.proof and not m.garden_proofs.has("flight_ringreturn"),"selected route supplies gust before dock but no stamp")
	check(fly(m,book.points.entry,32) and m.transition_to("hub") and m.garden_proofs.has("flight_ringreturn"),"actual normal return carrying original nectar earns one stamp")
	m.garden_proofs.clear()
	check(book.perform(m,"route/pond/fork,near")!="","select another trip explicitly")
	depart(m,"pond")
	for id in ["near","fork","far","fork","near"]: fly(m,book.points[id])
	check(m.cargo_total()>0 and not book.trip.proof,"taking yesterday's unsold honey cannot claim a fresh proof")
	check(fly(m,book.points.entry,32) and m.transition_to("hub") and m.garden_proofs.is_empty(),"return without current-trip honey leaves proof unsigned")
	check(book.perform(m,"route/pond/fork,near")!="","plan rescue test")
	depart(m,"pond")
	fly(m,m.field.flowers[0].p,24)
	for i in 80:m.step(.04,Vector2.ZERO,true,false)
	for id in ["near","fork","far","fork","near"]: fly(m,book.points[id])
	check(book.trip.proof,"finish selected marks before forced rescue")
	m.field.energy=.001
	m.step(.04,Vector2.RIGHT,false,false)
	check(m.at_home() and m.garden_proofs.is_empty(),"rescue after last mark cannot award a normal-return proof")

func terrain_test() -> void:
	var m=fixture({"glide":2,"flight_windcone":4,"flight_waterline":4,"flight_crossread":2})
	depart(m,"pond")
	var b=m.garden_practice
	var f=m.field
	var wind: Vector2=b._wind(f)
	place(m,b.points.near-wind*66,wind*160,wind)
	for i in 12:m.step(.04,wind,false,false)
	check(f.flight_speed_factor>1.2 and f.flight_energy_factor<=.65,"directional leaf increases actual travel speed and saves stamina")
	m.step(.04,-wind,false,false)
	check(b.trip.bonus_until==0.0 and f.flight_speed_factor==1.0,"turn against leaf cancels bonus")
	place(m,b.points.near.lerp(b.points.fork,.3),Vector2.RIGHT*230)
	m.step(.04,Vector2.RIGHT,false,false)
	check(is_equal_approx(f.flight_energy_factor,.6),"pond-only waterline drain")
	place(m,b.points.near.lerp(b.points.fork,.3)+Vector2(0,90))
	m.step(.04,Vector2.RIGHT,false,false)
	check(is_equal_approx(f.flight_energy_factor,1.0),"off waterline ordinary cost")
	place(m,b.points.fork);f.elapsed=4.7
	m.step(.04,Vector2.ZERO,false,false)
	check(b.perform(m,"next_wind").contains("右上"),"pond cue previews the next direction")
	m=fixture({"flight_veer":3})
	depart(m,"hedge")
	f=m.field;b=m.garden_practice
	var wall: Rect2=f.skills.obstruction(f,6)
	place(m,wall.get_center()-Vector2(0,wall.size.y*.5+f.BODY+5))
	var origin: Vector2=f.p
	b._shift(f,Vector2.DOWN*105)
	check(not wall.grow(f.BODY).has_point(f.p) and f.p.distance_to(origin)<20,"lateral movement cannot tunnel through solid hedge")

func forest_test() -> void:
	var m=fixture({"flight_draft":5,"flight_forkwind":2,"flight_twig":3,"flight_nearpass":2,"flight_fern":3,"flight_canopy":4,"flight_knothop":3,"flight_bursts":4})
	depart(m,"forest")
	var b=m.garden_practice
	var f=m.field
	place(m,b.points.fork-Vector2(55,0),Vector2.RIGHT*230)
	for i in 8:m.step(.03,Vector2.RIGHT,false,false)
	check(f.flight_speed_factor>1.2,"forest draft accelerates on the actual branch")
	check(b.perform(m,"switch")!="" and b.perform(m,"switch")=="","forest draft allows one timely change of branch")
	place(m,b.points.side);m.step(.02,Vector2.ZERO,false,false)
	var at: Vector2=f.p
	check(b.perform(m,"spring")!="" and is_equal_approx(at.distance_to(f.p),84),"stationary forest twig pushes rank-three distance")
	check(b.perform(m,"spring")=="","spring cannot repeatedly generate launches")
	place(m,b.points.leaf_b+Vector2(0,42),Vector2.RIGHT*230)
	m.step(.02,Vector2.ZERO,false,false)
	check(f.v.length()<190,"fern brakes inside expanded rank-three landing radius")
	place(m,b.points.near.lerp(b.points.fork,.45)+Vector2(0,70),Vector2.RIGHT*130)
	m.step(.02,Vector2.RIGHT,false,false)
	var one: float=f.flight_energy_factor
	f.elapsed+=6.0
	m.step(.02,Vector2.RIGHT,false,false)
	check(not is_equal_approx(one,f.flight_energy_factor) and minf(one,f.flight_energy_factor)<.56,"canopy shelter flips with actual wind")
	place(m,b.points.side+Vector2(44,0),Vector2(50,170))
	m.step(.02,Vector2.DOWN,false,false)
	check(f.manoeuvre_velocity is Vector2 and f.v.length()>130,"tight trunk arc changes commanded velocity")
	place(m,b.points.fork-Vector2(45,0),Vector2.LEFT*500,Vector2.LEFT)
	f.burst_left=.3
	m.step(.02,Vector2.LEFT,false,false)
	check(b.trip.shelter_end>f.elapsed,"upwind dash earns timed shelter in the gust")
	place(m,b.points.fork+Vector2(180,0))
	m.step(.02,Vector2.LEFT,false,false)
	check(b.trip.shelter_end==0.0,"leaving gust clears shelter")

func hedge_test() -> void:
	var m=fixture({"flight_threadgate":4,"flight_silkbend":2,"flight_sill":3,"flight_veer":3,"flight_webwind":4,"flight_lee":4,"flight_exitgust":3})
	depart(m,"hedge")
	var b=m.garden_practice
	var f=m.field
	var walls: Array=f.flight_hedges()
	check(walls.size()==2,"two visible hedge walls form a narrow physical gate")
	place(m,b.points.fork-Vector2(39,0),Vector2.RIGHT*90)
	m.step(.02,Vector2.RIGHT,false,false)
	check(b.perform(m,"fold")!="","player folds at the opening")
	var y: float=f.p.y
	for i in 9:m.step(.03,Vector2(1,.75).normalized(),false,false)
	check(f.p.x>b.points.fork.x and absf(f.p.y-y)<6 and not f.flight_blocked(f.p,f.p,16),"folded input follows clear gate axis")
	place(m,b.points.fork-Vector2(48,69),Vector2.RIGHT*230)
	var before: float=f.collision_seconds
	for i in 22:m.step(.025,Vector2.RIGHT,false,false)
	check(f.collision_seconds>before and f.p.x<b.points.fork.x,"off-axis flight meets the solid hedge instead of crossing")
	check(not f.clear_line(b.points.fork-Vector2(80,69),b.points.fork+Vector2(80,-69)) or not f.clear_line(walls[0].get_center()-Vector2(70,0),walls[0].get_center()+Vector2(70,0)),"solid hedge interrupts lines of sight")
	place(m,b.points.fork+Vector2(45,0),Vector2.RIGHT*230)
	m.step(.02,Vector2.ZERO,false,false)
	check(f.v.length()<180,"threshold allows short-braking without entering the hedge")
	place(m,b.points.fork);m.step(.02,Vector2.ZERO,false,false)
	check(b.perform(m,"wind").contains("风向"),"silk shows real wind without attacking")
	var face: Vector2=f.face
	var start: Vector2=f.p
	check(b.perform(m,"veer/down")!="" and f.face==face and start.distance_to(f.p)<66,"lateral slide preserves facing and stops before solid hedge")
	place(m,b.points.near.lerp(b.points.fork,.6),Vector2.RIGHT*130)
	m.step(.02,Vector2.RIGHT,false,false)
	check(is_equal_approx(f.flight_energy_factor,.54),"hedge corridor applies best terrain rate")
	place(m,b.points.near.lerp(b.points.fork,.6)+Vector2(0,95))
	m.step(.02,Vector2.RIGHT,false,false)
	check(is_equal_approx(f.flight_energy_factor,1),"outside hedge corridor restores normal drain")

func route_tools_test() -> void:
	var m=fixture({"flight_bearing":3,"flight_cutover":3,"flight_launch":3,"slalom":2,"flight_oldpath":4})
	depart(m,"pond")
	var b=m.garden_practice
	var f=m.field
	for i in 18:m.step(.03,Vector2.RIGHT,false,false)
	check(b.trip.speed>1.3 and f.flight_speed_factor>1.3,"leave launch leaf under directional movement")
	check(fly(m,b.points.near),"reach start of familiar shoreline")
	var distance: String=b.perform(m,"bearing")
	check(distance.contains("原路") and distance.contains("近路"),"read real flown-route and visible shortcut costs")
	check(fly(m,b.points.ring_a) and fly(m,b.points.ring_b),"fly through different reed rings in arrow order")
	check(b.trip.speed>=1.64 and b.trip.bonus_until>f.elapsed,"reed corridor awards longer rank-two speed boost")
	check(fly(m,b.points.fork) and fly(m,b.points.far),"record the outward path")
	check(fly(m,b.points.fork) and fly(m,b.points.near) and fly(m,b.points.entry),"record a real normal return path")
	check(m.transition_to("hub") and b.memory.paths.pond.size()>8,"store real per-garden path bends")
	depart(m,"pond")
	var home: Array=b.memory.paths.pond
	var k:=int(home.size()/2)
	var current:=Vector2(home[k][0],home[k][1])
	var inward:=current.direction_to(Vector2(home[k+1][0],home[k+1][1]))
	place(m,current,inward*130,inward)
	m.step(.02,inward,false,false)
	check(is_equal_approx(m.field.flight_energy_factor,.66),"same return segment and direction reuses previous path")
	m.step(.02,-inward,false,false)
	check(is_equal_approx(m.field.flight_energy_factor,1),"opposite heading cannot claim old return-path savings")
func _initialize() -> void:
	sign_test()
	var slow:=brake(1)
	var fast:=brake(5)
	check(absf(slow[0]-.55)<.025 and absf(fast[0]-.26)<.025 and fast[1]<slow[1]*.6,"braking ranks decelerate in specified time and distance")
	energy_test()
	home_test()
	terrain_test()
	forest_test()
	hedge_test()
	route_tools_test()
	print("Four Gardens flight: %d checks, %d failures" % [checks,fails])
	quit(1 if fails>0 else 0)
