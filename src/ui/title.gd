class_name TitleScreen
extends Control
## The way in: the airplane waiting on the pad, the name, and one button.

signal started

const VIEW_FROM := 40.0  ## degrees round from the nose toward the right wing
const DISTANCE := 22.0
const EYE_HEIGHT := 3.6
const LOOK_HEIGHT := 2.2
const ASIDE := 3.8  ## aim left of the airplane, so it stands beside the words
const FOV := 45.0
const CONTROLS: Array[String] = [
	"Mouse: click switches, drag levers",
	"Arrows: yoke (down raises the nose)",
	"Page Up / Down: throttle",
	"Esc: pause",
]

var world: World
var airplane := Airplane172.new()
var card := PanelContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_scene()
	_build_card()


func _build_scene() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	world = (load("res://src/ui/world/world.tscn") as PackedScene).instantiate()
	viewport.add_child(world)

	var pad: Dictionary = WorldData.load_world().pad
	var parked := Vector3(pad.east_m, 0.0, -pad.north_m)
	airplane.position = parked
	world.add_child(airplane)
	_add_shadow(parked)

	var toward := Vector3.RIGHT.rotated(Vector3.UP, -deg_to_rad(VIEW_FROM))
	var aside := toward.cross(Vector3.UP)  # the camera's left
	var eye := parked + toward * DISTANCE + Vector3(0.0, EYE_HEIGHT, 0.0)
	var aim := parked + aside * ASIDE + Vector3(0.0, LOOK_HEIGHT, 0.0)
	world.camera.fov = FOV
	world.camera.look_at_from_position(eye, aim)


## The ground takes no light, so it can't catch a real shadow. Without one the
## airplane seems to float.
func _add_shadow(under: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.0, 0.0, 0.0, 0.3)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Wing, body, and tail, each a touch higher so they don't flicker.
	var shapes: Array[Rect2] = [Rect2(-0.5, -5.6, 1.5, 11.2), Rect2(-4.6, -0.55, 7.1, 1.1),
			Rect2(-4.6, -1.7, 0.9, 3.4)]
	for i in shapes.size():
		var flat := PlaneMesh.new()
		flat.size = shapes[i].size
		var shade := MeshInstance3D.new()
		shade.mesh = flat
		shade.material_override = material
		var middle := shapes[i].get_center()
		shade.position = under + Vector3(middle.x, 0.02 + 0.002 * i, middle.y)
		world.add_child(shade)


func _build_card() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", Look.box(Color(Look.INK, 0.86), Look.EDGE, 2, 8, 24))
	margin.add_child(card)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	column.add_child(Look.label("FlightXP", 76, Look.AMBER))
	column.add_child(Screen.paragraph("Fly a Cessna 172 the way its pilot would.", 22))
	column.add_child(Look.label("Controls", 16, Look.MUTED))
	for line in CONTROLS:
		column.add_child(Look.label(line, 17))
	var play := Look.button("Play", 30, true)
	play.custom_minimum_size.y = 64
	play.pressed.connect(func() -> void: started.emit())
	column.add_child(play)
	column.add_child(Screen.paragraph("A game, not flight training. Never use it to fly a real aircraft.",
			14, Look.MUTED))
	play.grab_focus.call_deferred()
