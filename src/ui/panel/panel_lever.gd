class_name PanelLever
extends PanelWidget
## A sliding control. Drag it, or use the mouse wheel (Shift for fine steps).

const STEP := 0.05
const FINE_STEP := 0.01

var low := 0.0
var high := 1.0
var low_text := ""
var high_text := ""
var knob := Look.CREAM

var _dragging := false


func _init(for_key := "", with_title := "", limits := Vector2(0, 1), ends: Array[String] = ["", ""],
		knob_color := Look.CREAM) -> void:
	super(for_key, with_title, Vector2(150, 54))
	low = limits.x
	high = limits.y
	low_text = ends[0]
	high_text = ends[1]
	knob = knob_color


func release() -> void:
	_dragging = false


func _track() -> Rect2:
	var body := body_rect()
	return Rect2(body.position.x + 12, body.position.y, body.size.x - 24, body.size.y)


func _use(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null:
		accept_event()
		var step := FINE_STEP if click.shift_pressed else STEP
		match click.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = click.pressed
				if click.pressed:
					_drag_to(click.position.x)
			MOUSE_BUTTON_WHEEL_UP:
				if click.pressed:
					commanded.emit(key, float(value) + step)
			MOUSE_BUTTON_WHEEL_DOWN:
				if click.pressed:
					commanded.emit(key, float(value) - step)
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		_drag_to(motion.position.x)
		accept_event()


func _drag_to(x: float) -> void:
	var track := _track()
	commanded.emit(key, clampf(remap(x, track.position.x, track.end.x, low, high), low, high))


func _draw_body() -> void:
	var track := _track()
	var middle := track.position.y + 9
	draw_line(Vector2(track.position.x, middle), Vector2(track.end.x, middle), Look.FACE, 6)
	for i in 5:
		var x := lerpf(track.position.x, track.end.x, i / 4.0)
		draw_line(Vector2(x, middle + 7), Vector2(x, middle + 11), Look.MUTED, 1)
	var at := remap(float(value) if value != null else low, low, high, track.position.x, track.end.x)
	draw_circle(Vector2(at, middle), 9, Look.INK)
	draw_circle(Vector2(at, middle), 7, knob)


## The two ends are named in the bottom corners.
func words() -> Array[Words]:
	var font := get_theme_default_font()
	var low_end := Words.new(low_text, Vector2(0, size.y - 9), 13, Look.MUTED)
	var high_end := Words.new(high_text, low_end.at, 13, Look.MUTED)
	low_end.at.x = 8 + low_end.box(font).size.x / 2.0
	high_end.at.x = size.x - 8 - high_end.box(font).size.x / 2.0
	var all := super()
	all.append(low_end)
	all.append(high_end)
	return all
