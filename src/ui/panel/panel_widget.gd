class_name PanelWidget
extends Control
## Base for everything on the panel you can point at. Clicking the title
## checks the control without moving it.

signal commanded(key: String, value: Variant)
signal looked(key: String)

const TITLE_HEIGHT := 18.0

var key := ""
var title := ""
var value: Variant
var highlighted := false

var _pulse := 0.0


func _init(for_key := "", with_title := "", min_size := Vector2(64, 60)) -> void:
	key = for_key
	title = with_title
	custom_minimum_size = min_size
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tooltip_text = "Click the name to check it without moving it."


func show_value(new_value: Variant) -> void:
	if new_value != value:
		value = new_value
		queue_redraw()


func set_highlighted(on: bool) -> void:
	if on != highlighted:
		highlighted = on
		_pulse = 0.0
		queue_redraw()


## Where the moving part is, below the title.
func body_rect() -> Rect2:
	return Rect2(4, TITLE_HEIGHT + 2, size.x - 8, size.y - TITLE_HEIGHT - 6)


## Lets go of anything held down. Called when the window loses focus.
func release() -> void:
	pass


func _process(delta: float) -> void:
	if highlighted:
		_pulse += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
			and click.position.y < TITLE_HEIGHT):
		looked.emit(key)
		accept_event()
	else:
		_use(event)


## Overridden by each kind of control.
func _use(_event: InputEvent) -> void:
	pass


func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, size)
	draw_style_box(Look.box(Look.PANEL_DARK, Look.EDGE, 1, 4, 0), frame)
	Look.text_centered(self, title, Vector2(size.x / 2.0, TITLE_HEIGHT / 2.0 + 1), 12, Look.CREAM)
	_draw_body()
	draw_highlight(self, frame, highlighted, _pulse)


func _draw_body() -> void:
	pass


static func draw_highlight(on: Control, frame: Rect2, active: bool, pulse: float) -> void:
	if active:
		var glow := Look.AMBER
		glow.a = 0.65 + 0.35 * cos(pulse * 5.0)
		on.draw_style_box(Look.box(Color(Look.AMBER, 0.10), glow, 4, 4, 0), frame)
