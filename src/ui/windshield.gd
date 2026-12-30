class_name Windshield
extends Control
## A simple view out the front while parked. The real 3D world replaces it in Stage 2.

var state: AirplaneState
var _blade := 0.0


func _process(delta: float) -> void:
	if state != null:
		_blade = fposmod(_blade + state.rpm * delta * 0.02, TAU)
		queue_redraw()


func _draw() -> void:
	var horizon := size.y * 0.58
	draw_rect(Rect2(Vector2.ZERO, size), Look.SKY)
	draw_rect(Rect2(0, horizon - 34, size.x, 34), Look.SKY_LOW)
	for i in 9:
		var x := size.x * i / 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 130, horizon), Vector2(x, horizon - 12 - (i * 7) % 17),
				Vector2(x + 130, horizon)]), Color("#7fa98c"))
	draw_rect(Rect2(0, horizon, size.x, size.y - horizon), Look.GRASS)
	# The pad, the runway beyond it, and a water tower.
	draw_rect(Rect2(0, horizon + 14, size.x, 13), Color("#6b6e6a"))
	for i in 26:
		draw_rect(Rect2(i * 50.0 + 8, horizon + 19.5, 26, 2), Look.CREAM)
	draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.30, horizon + 42), Vector2(size.x * 0.70, horizon + 42),
			Vector2(size.x * 0.98, size.y), Vector2(size.x * 0.02, size.y)]), Color("#7c7f7a"))
	var tower := Vector2(size.x * 0.82, horizon)
	draw_line(tower + Vector2(-9, 0), tower + Vector2(-6, -30), Look.CREAM, 2)
	draw_line(tower + Vector2(9, 0), tower + Vector2(6, -30), Look.CREAM, 2)
	draw_circle(tower + Vector2(0, -38), 14, Look.CREAM)
	_draw_propeller(Vector2(size.x / 2.0, size.y - 14))


func _draw_propeller(hub: Vector2) -> void:
	var reach := 170.0
	var rpm := state.rpm if state != null else 0.0
	if rpm > 500.0:
		draw_circle(hub, reach, Color(1, 1, 1, 0.13))
		draw_arc(hub, reach, PI, TAU, 64, Color(1, 0.85, 0.3, 0.35), 3.0, true)
	else:
		for side: float in [0.0, PI]:
			var along := Vector2.from_angle(_blade + side + 0.5)
			draw_line(hub, hub + along * reach, Color("#2f322e"), 13, true)
			draw_line(hub + along * (reach - 16), hub + along * reach, Look.YELLOW, 13, true)
	# The nose of the airplane.
	var cowl := PackedVector2Array()
	for i in 25:
		cowl.append(Vector2(size.x / 2.0, size.y + 30) + Vector2.from_angle(PI + PI * i / 24.0) * Vector2(250, 74))
	draw_colored_polygon(cowl, Look.CREAM)
	draw_polyline(cowl, Look.RED, 6.0, true)
