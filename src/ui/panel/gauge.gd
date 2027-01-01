class_name Gauge
extends PanelWidget
## A round instrument, drawn in code. Clicking anywhere on it checks it.

enum Style { DIAL, ATTITUDE, HEADING, TURN }

@export var style := Style.DIAL
@export var min_value := 0.0
@export var max_value := 100.0
@export var start_angle := 135.0  ## degrees, clockwise from three o'clock
@export var sweep := 270.0
@export var major := 20.0  ## a tick at every one of these
@export var label_every := 1  ## a number at every this many ticks
@export var divide_by := 1.0
@export var unit := ""
@export var green := Vector2.ZERO
@export var yellow := Vector2.ZERO
@export var red_line := INF
@export var smoothing := 0.12
@export var title_at := Vector2(0, 0.74)  ## in gauge radii from the center
@export var unit_at := Vector2(0, 0.27)

var second := 0.0  ## bank for the attitude gauge, slip for the turn gauge
var _shown := 0.0
var _shown_second := 0.0


func _init(for_key := "", with_title := "", diameter := 102.0) -> void:
	super(for_key, with_title, Vector2(diameter, diameter))
	tooltip_text = "Click to check this gauge."


func body_rect() -> Rect2:
	return Rect2(Vector2.ZERO, size)


func _process(delta: float) -> void:
	super(delta)
	var target := float(value) if value != null else 0.0
	var ease_by := 1.0 - exp(-delta / maxf(smoothing, 0.001))
	var behind := absf(target - _shown)
	if style == Style.HEADING:
		behind = absf(rad_to_deg(angle_difference(deg_to_rad(_shown), deg_to_rad(target))))
	if behind > (max_value - min_value) * 0.0005 or absf(second - _shown_second) > 0.01:
		if style == Style.HEADING:  # turn through north, not all the way round
			_shown = fposmod(rad_to_deg(lerp_angle(deg_to_rad(_shown), deg_to_rad(target), ease_by)), 360.0)
		else:
			_shown = lerpf(_shown, target, ease_by)
		_shown_second = lerpf(_shown_second, second, ease_by)
		queue_redraw()


## What the needle or card reads right now, which lags a little behind.
func shown() -> float:
	return _shown


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		looked.emit(key)
		accept_event()


func _angle(at: float) -> float:
	return deg_to_rad(start_angle + sweep * clampf(inverse_lerp(min_value, max_value, at), -0.02, 1.02))


func _draw() -> void:
	var center := size / 2.0
	var radius := minf(size.x, size.y) / 2.0 - 3.0
	draw_circle(center, radius, Look.EDGE)
	draw_circle(center, radius - 2, Look.FACE)
	match style:
		Style.DIAL: _draw_dial(center, radius - 4)
		Style.ATTITUDE: _draw_attitude(center, radius - 4)
		Style.HEADING: _draw_heading(center, radius - 4)
		Style.TURN: _draw_turn(center, radius - 4)
	if highlighted:
		var glow := Look.AMBER
		glow.a = 0.65 + 0.35 * cos(_pulse * 5.0)
		draw_arc(center, radius - 1, 0, TAU, 64, glow, 5.0, true)


func _arc(center: Vector2, radius: float, band: Vector2, color: Color) -> void:
	if band != Vector2.ZERO:
		draw_arc(center, radius - 2, _angle(band.x), _angle(band.y), 32, color, 4.0, true)


func _draw_dial(center: Vector2, radius: float) -> void:
	var small := radius < 44.0
	_arc(center, radius, green, Look.GREEN)
	_arc(center, radius, yellow, Look.YELLOW)
	var count := roundi((max_value - min_value) / major)
	for i in count + 1:
		var mark := min_value + i * major
		var along := Vector2.from_angle(_angle(mark))
		draw_line(center + along * (radius - 8), center + along * (radius - 1), Look.CREAM, 2.0, true)
		if i % label_every == 0:
			Look.text_centered(self, str(roundi(mark / divide_by)), center + along * (radius - 15),
					9 if small else 11, Look.CREAM)
	if red_line != INF:
		var red := Vector2.from_angle(_angle(red_line))
		draw_line(center + red * (radius - 9), center + red * radius, Look.RED, 4.0, true)
	Look.text_centered(self, title, center + title_at * radius, 9 if small else 11, Look.CREAM)
	Look.text_centered(self, unit, center + unit_at * radius, 8 if small else 9, Look.MUTED)
	var needle := Vector2.from_angle(_angle(_shown))
	draw_line(center - needle * radius * 0.15, center + needle * (radius - 10), Look.AMBER, 3.0, true)
	draw_circle(center, 4 if small else 6, Look.EDGE)


func _draw_attitude(center: Vector2, radius: float) -> void:
	var tilt := -deg_to_rad(_shown_second)
	var shift := clampf(_shown / 30.0, -0.8, 0.8)
	draw_circle(center, radius, Look.SKY)
	# The ground is the part of the disc below a tilted line.
	var points := PackedVector2Array()
	var start := asin(shift)
	for i in 33:
		points.append(center + Vector2.from_angle(lerpf(start, PI - start, i / 32.0)).rotated(tilt) * radius)
	draw_colored_polygon(points, Color("#8a5a33"))
	draw_line(points[0], points[32], Look.CREAM, 2.0, true)
	draw_line(center + Vector2(-radius * 0.55, 0), center + Vector2(-radius * 0.18, 0), Look.AMBER, 4.0, true)
	draw_line(center + Vector2(radius * 0.18, 0), center + Vector2(radius * 0.55, 0), Look.AMBER, 4.0, true)
	draw_circle(center, 3, Look.AMBER)
	Look.text_centered(self, title, center + Vector2(0, radius * 0.7), 11, Look.CREAM)


func _draw_heading(center: Vector2, radius: float) -> void:
	for i in 12:
		var along := Vector2.from_angle(deg_to_rad(i * 30.0 - _shown - 90.0))
		draw_line(center + along * (radius - 7), center + along * (radius - 1), Look.CREAM, 2.0, true)
		var names: Dictionary[int, String] = {0: "N", 3: "E", 6: "S", 9: "W"}
		Look.text_centered(self, names.get(i, str(i * 3)), center + along * (radius - 14), 11, Look.CREAM)
	var nose := PackedVector2Array([center + Vector2(0, -20), center + Vector2(8, 5), center + Vector2(0, 0), center + Vector2(-8, 5)])
	draw_colored_polygon(nose, Look.AMBER)
	draw_line(center + Vector2(0, -radius), center + Vector2(0, -radius + 10), Look.AMBER, 3.0)
	Look.text_centered(self, title, center + Vector2(0, 13), 8, Look.MUTED)


func _draw_turn(center: Vector2, radius: float) -> void:
	for side: float in [-1.0, 1.0]:
		var level := Vector2(side * radius, 0)
		draw_line(center + level * 0.85, center + level, Look.CREAM, 2.0)
		var standard := Vector2.from_angle(deg_to_rad(20.0)) * Vector2(side, 1) * radius
		draw_line(center + standard * 0.85, center + standard, Look.CREAM, 2.0)
	var wing := Vector2.from_angle(deg_to_rad(clampf(_shown * 20.0 / 3.0, -45, 45))) * radius * 0.7
	draw_line(center - wing, center + wing, Look.AMBER, 4.0, true)
	draw_circle(center, 6, Look.AMBER)
	Look.text_centered(self, title, center + Vector2(0, -radius * 0.45), 11, Look.CREAM)
	var tube := Rect2(center + Vector2(-26, radius * 0.45), Vector2(52, 13))
	draw_rect(tube, Look.CREAM)
	draw_circle(tube.get_center() + Vector2(clampf(_shown_second, -1, 1) * 20, 0), 5, Look.INK)
