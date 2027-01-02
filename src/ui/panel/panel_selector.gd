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
	for option: Variant in options:
		if _chosen(option):
			draw_rect(option_rect(option).grow(-2), Look.AMBER)


func _chosen(option: Variant) -> bool:
	return value != null and option == value


func words() -> Array[Words]:
	var all := super()
	for i in options.size():
		all.append(Words.new(names[i], option_rect(options[i]).get_center(), 14,
				Look.INK if _chosen(options[i]) else Look.CREAM))
	return all
