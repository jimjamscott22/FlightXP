class_name YokePad
extends PanelWidget
## Stands in for the yoke until keyboard flying arrives. Drag, and it springs back.

var pitch := 0.0
var roll := 0.0
var _dragging := false


func _init() -> void:
	super("pitch_input", "YOKE (drag)", Vector2(126, 110))
	tooltip_text = "Drag to move the yoke. Down is back, which raises the nose."


func show_yoke(new_pitch: float, new_roll: float) -> void:
	if new_pitch != pitch or new_roll != roll:
		pitch = new_pitch
		roll = new_roll
		queue_redraw()


func release() -> void:
	if _dragging:
		_dragging = false
		commanded.emit("pitch_input", 0.0)
		commanded.emit("roll_input", 0.0)


func _use(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			_dragging = true
			_drag_to(click.position)
		else:
			release()
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		accept_event()
		_drag_to(motion.position)


func _reach() -> Vector2:
	return body_rect().size / 2.0 - Vector2(14, 14)


func _drag_to(at: Vector2) -> void:
	var offset := (at - body_rect().get_center()) / _reach()
	commanded.emit("pitch_input", offset.y)
	commanded.emit("roll_input", offset.x)


func _draw_body() -> void:
	var body := body_rect()
	var center := body.get_center()
	draw_rect(body, Look.FACE)
	draw_line(Vector2(center.x, body.position.y), Vector2(center.x, body.end.y), Look.PANEL, 1)
	draw_line(Vector2(body.position.x, center.y), Vector2(body.end.x, center.y), Look.PANEL, 1)
	var at := center + Vector2(roll, pitch) * _reach()
	draw_circle(at, 11, Look.AMBER)


func words() -> Array[Words]:
	var body := body_rect()
	var all := super()
	all.append(Words.new("BACK", Vector2(body.get_center().x, body.end.y - 8), 14, Look.MUTED))
	return all
