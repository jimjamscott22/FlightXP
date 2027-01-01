class_name Nose
extends Control
## The front of the airplane, drawn over the view when looking ahead.

var state: AirplaneState
var _blade := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if state != null:
		_blade = fposmod(_blade + state.rpm * delta * 0.02, TAU)
		queue_redraw()


func _draw() -> void:
	var hub := Vector2(size.x / 2.0, size.y - 6)
	var reach := 110.0
	var rpm := state.rpm if state != null else 0.0
	if rpm > 500.0:
		draw_circle(hub, reach, Color(1, 1, 1, 0.09))
		draw_arc(hub, reach, PI, TAU, 64, Color(1, 0.85, 0.3, 0.3), 3.0, true)
	else:
		for side: float in [0.0, PI]:
			var along := Vector2.from_angle(_blade + side + 0.5)
			draw_line(hub, hub + along * reach, Color("#2f322e"), 10, true)
			draw_line(hub + along * (reach - 12), hub + along * reach, Look.YELLOW, 10, true)
	var cowl := PackedVector2Array()
	for i in 25:
		cowl.append(Vector2(size.x / 2.0, size.y + 14) + Vector2.from_angle(PI + PI * i / 24.0) * Vector2(190, 44))
	draw_colored_polygon(cowl, Look.CREAM)
	draw_polyline(cowl, Look.RED, 5.0, true)
