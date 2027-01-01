class_name PanelSelector
extends PanelWidget
## A control with several positions, side by side. The key springs back from Start.

var options: Array = []
var names: Array[String] = []
var _holding_start := false


func _init(for_key := "", with_title := "", choices: Array = [], labels: Array[String] = []) -> void:
	super(for_key, with_title, Vector2(46.0 * choices.size() + 8, 50))
	options = choices
	names = labels


func option_rect(option: Variant) -> Rect2:
	var body := body_rect()
	var width := body.size.x / options.size()
	return Rect2(body.position + Vector2(width * options.find(option), 0), Vector2(width, body.size.y))


func release() -> void:
	if _holding_start:
		_holding_start = false
		commanded.emit(key, "BOTH")


func _use(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not click.pressed:
		release()
		return
	for option: Variant in options:
		if option_rect(option).has_point(click.position):
			_holding_start = option is String and option == "START"
			commanded.emit(key, option)


func _draw_body() -> void:
	draw_rect(body_rect(), Look.FACE)
	for i in options.size():
		var rect := option_rect(options[i])
		var chosen: bool = value != null and options[i] == value
		if chosen:
			draw_rect(rect.grow(-2), Look.AMBER)
		Look.text_centered(self, names[i], rect.get_center(), 12, Look.INK if chosen else Look.CREAM)
