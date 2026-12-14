extends Node2D

var binding := false
var source := Vector2.ZERO
var age := 0.0

func _process(delta:float)->void:
	age += delta
	var duration := 0.48 if binding else 0.28
	if age >= duration:
		queue_free()
	else:
		modulate.a = 1.0 - smoothstep(duration*0.45,duration,age)
		queue_redraw()

func _draw()->void:
	var tint := Color("#ffe49c") if binding else Color("#ff9273")
	var edge := Color("#613c45")
	var direction := source.normalized()
	if source.length() > 9.0 and age < 0.14:
		var start := source - direction*5.0
		draw_line(start,direction*6.0,edge,1.6,true)
		draw_line(start,direction*6.0,tint,0.8,true)
	if binding:
		var radius := lerpf(12.0,7.5,smoothstep(0.0,0.22,age))
		draw_arc(Vector2.ZERO,radius,0,TAU,24,edge,2.0,true)
		draw_arc(Vector2.ZERO,radius,0,TAU,24,tint,1.1,true)
		var buckle := Rect2(Vector2(-2.5,-radius-1.5),Vector2(5,3))
		draw_rect(buckle,edge)
		draw_rect(buckle,tint,false,0.75)
	else:
		for i in 6:
			var ray := Vector2.from_angle(direction.angle()+TAU*i/6.0)
			var inner := ray*(6.0+age*17.0)
			draw_line(inner,inner+ray*4.0,tint,1.3,true)
