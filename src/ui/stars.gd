class_name Stars
extends Control
## Three stars, some of them earned.

var earned := 0
var star_size := 14.0


func _init(count := 0, radius := 14.0) -> void:
	earned = count
	star_size = radius
	custom_minimum_size = Vector2(radius * 6.9, radius * 2.0)


func _draw() -> void:
	for i in 3:
		var center := Vector2(star_size * (1.0 + i * 2.4), size.y / 2.0)
		var points := PackedVector2Array()
		for p in 10:
			var reach := star_size if p % 2 == 0 else star_size * 0.42
			points.append(center + Vector2.from_angle(-PI / 2.0 + p * PI / 5.0) * reach)
		if i < earned:
			draw_colored_polygon(points, Look.AMBER)
		else:
			points.append(points[0])
			draw_polyline(points, Look.EDGE.lightened(0.2), 2.0, true)
