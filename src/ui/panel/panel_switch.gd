class_name PanelSwitch
extends PanelWidget
## An on/off switch.

var on_text := "ON"
var off_text := "OFF"


func _init(for_key := "", with_title := "", words: Array[String] = ["ON", "OFF"]) -> void:
	super(for_key, with_title, Vector2(66, 56))
	on_text = words[0]
	off_text = words[1]


func _use(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		commanded.emit(key, not bool(value))
		accept_event()


func _draw_body() -> void:
	var is_on := bool(value)
	var body := body_rect()
	var half := Vector2(body.size.x, body.size.y / 2.0)
	var top := Rect2(body.position, half)
	var bottom := Rect2(body.position + Vector2(0, half.y), half)
	draw_rect(body, Look.FACE)
	draw_rect((top if is_on else bottom).grow(-2), Look.AMBER if is_on else Look.MUTED)


func words() -> Array[Words]:
	var is_on := bool(value)
	var body := body_rect()
	var x := body.get_center().x
	var all := super()
	all.append(Words.new(on_text, Vector2(x, body.position.y + body.size.y * 0.25), 14,
			Look.INK if is_on else Look.MUTED))
	all.append(Words.new(off_text, Vector2(x, body.position.y + body.size.y * 0.75), 14,
			Look.MUTED if is_on else Look.INK))
	return all
