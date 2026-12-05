extends RefCounted
const Layout = preload("res://region_greybox/layout.gd")
const Stations = preload("res://region_game/courtyard_stations.gd")
const Props = preload("res://art_props.gd")
const Sprites = preload("res://art_sprites.gd")
const INK := Color("513c2c")
const HONEY := Color("e7bd61")
const PAPER := Color("fff1c5")

static func draw_field(v,m) -> void:
	if not m.completed: return
	for station in m.campaign_economy.stations(m):
		if not v._visible(station.p): continue
		var pt: Vector2 = station.p
		v._ground_shadow(pt,Vector2(26,7),.25)
		v.draw_line(pt-Vector2(18,0),pt-Vector2(16,26),INK,5,true)
		v.draw_line(pt+Vector2(18,0),pt+Vector2(16,-26),INK,5,true)
		v._ellipse(pt-Vector2(0,26),Vector2(25,9),Color("87633f"))
		v._ellipse(pt-Vector2(0,28),Vector2(19,5),Color("c1975f"))
		Stations.goods(v,Stations.JAR,pt-Vector2(0,26),.54)
		if pt.distance_to(m.field.p)<140: caption(v,pt-Vector2(0,64),station.name+" · 花园本领")
	for marker in m.garden_practice.markers(m):
		var pt: Vector2 = marker.p
		if not v._visible(pt): continue
		match marker.get("kind","flower"):
			"ring":
				for sign_side: int in [-1,1]:
					var foot := pt+Vector2(sign_side*16,20)
					Props.stalk(v,pt+Vector2(0,-38),pt+Vector2(sign_side*30,-38),foot+Vector2(sign_side*7,-8),foot,3)
				v.draw_line(pt+Vector2(-6,3),pt+Vector2(7,3),PAPER,2,true)
				v.draw_line(pt+Vector2(7,3),pt+Vector2(2,-1),PAPER,2,true)
			"leaf":
				Sprites.small_leaf(v,pt+Vector2(-16,7),pt+Vector2(19,-9),12)
				v._ellipse(pt+Vector2(-1,-4),Vector2(3,2.5),Color("e1f3df"))
			_:
				Props.stalk(v,pt-Vector2(1,13),pt-Vector2(4,9),pt-Vector2(4,3),pt,2)
				for i in 5:
					v._ellipse(pt-Vector2(1,15)+Vector2.from_angle(i*TAU/5)*5,Vector2(4,3),Color("dbadcc"))
				v._ellipse(pt-Vector2(1,15),Vector2(3,3),HONEY)
		if pt.distance_to(m.field.p)<95: caption(v,pt-Vector2(0,44),marker.label)

static func caption(v,pt:Vector2,words:String) -> void:
	var font: Font = v.feedback_font
	if font==null: return
	var size := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
	var start := pt-Vector2(size.x*.5,0)
	v.draw_string_outline(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,4,INK)
	v.draw_string(font,start,words,HORIZONTAL_ALIGNMENT_LEFT,-1,16,PAPER)

static func courtyard(v,m) -> void:
	if not m.completed:return
	for garden in m.garden_practice.bloom.markers(m):
		var bed: Vector2 = garden.p
		v._ellipse(bed,Vector2(14,6),Color("866144"))
		for offset in [-6,4]:
			var stem := bed+Vector2(offset,-15+offset*.4)
			Props.stalk(v,stem,stem+Vector2(0,5),bed+Vector2(offset,0),bed,1.7)
			for petal in 5: v._ellipse(stem+Vector2.from_angle(petal*TAU/5)*3,Vector2(3,2.5),Color("e1a6b1"))
			v._ellipse(stem,Vector2(2,2),HONEY)
	var lamp: Vector2=m.HUB_LAMP
	v.draw_line(lamp,lamp+Vector2(0,-50),INK,5,true)
	v.draw_line(lamp+Vector2(0,-50),lamp+Vector2(16,-55),INK,4,true)
	v.draw_line(lamp+Vector2(16,-55),lamp+Vector2(16,-44),INK,2,true)
	if m.garden_lit: v._ellipse(lamp+Vector2(16,-36),Vector2(21,22),Color("f8d67f57"))
	v._ellipse(lamp+Vector2(16,-36),Vector2(10,12),HONEY if m.garden_lit else Color("926f4d"))
	if not m.garden_lit and m.signatures_learned()>=2: caption(v,lamp+Vector2(0,-66),"花径灯 · E")
	if "feast" not in m.owned: return
	var bell: Vector2=m.HUB_BELL
	for x in [-54,47]:
		v.draw_line(bell+Vector2(x,0),bell+Vector2(x+2,-25),INK,6,true)
	v.draw_colored_polygon(PackedVector2Array([bell+Vector2(-69,-25),bell+Vector2(52,-25),bell+Vector2(65,-36),bell+Vector2(-53,-36)]),Color("a67d53"))
	var opts:=["gather","beat","bag","wings","supply","market"]
	for i in m.garden_proofs.size():
		var icon: String=opts[m.Catalog.data().caps.find(m.garden_proofs[i])]
		v.UIArt.painted_icon(v,icon,bell+Vector2(-54+(i%3)*28,-43-(i/3)*15),10)
	v.draw_line(bell+Vector2(50,-29),bell+Vector2(43,-72),INK,4,true)
	v.draw_line(bell+Vector2(43,-72),bell+Vector2(23,-70),INK,4,true)
	v.draw_line(bell+Vector2(23,-70),bell+Vector2(23,-61),INK,2,true)
	v.draw_colored_polygon(PackedVector2Array([bell+Vector2(19,-61),bell+Vector2(27,-61),bell+Vector2(32,-48),bell+Vector2(14,-48)]),HONEY)
	caption(v,bell+Vector2(0,-84),"四园蜜宴" if m.feast_rung else "敲铃开席 · E")
