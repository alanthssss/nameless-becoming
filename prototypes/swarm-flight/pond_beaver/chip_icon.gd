extends Control
const Art = preload("res://pond_beaver/art.gd")
func _draw() -> void:
	Art.draw_chip(self,size*0.5,minf(size.x,size.y)*0.9)
