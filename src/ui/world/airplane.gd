class_name Airplane172
extends Node3D
## The airplane seen from outside, built from simple shapes. The nose points +X
## (east, in the world) and the wheels stand on y = 0. Looks only: no rules.

const PAINT := Color("#ccc4b0")  ## darker than the panel's cream, or sunlight washes it out
const TRIM := Color("#c9422f")
const GLASS := Color("#27343d")
const METAL := Color("#8d908a")
const TIRE := Color("#1c1e1b")


func _init() -> void:
	# Body: cabin, engine cowl, and a tail that tapers away.
	_block(Vector3(0.4, 1.35, 0.0), Vector3(2.4, 1.1, 1.1), PAINT)
	_rod(Vector3(1.6, 1.3, 0.0), Vector3(2.5, 1.25, 0.0), 0.55, 0.38, PAINT)
	_rod(Vector3(-0.8, 1.38, 0.0), Vector3(-4.6, 1.5, 0.0), 0.54, 0.12, PAINT)
	_block(Vector3(0.75, 1.68, 0.0), Vector3(1.72, 0.36, 1.14), GLASS)
	_block(Vector3(0.4, 1.22, 0.0), Vector3(2.42, 0.13, 1.12), TRIM)
	# High wing on two struts, with painted tips.
	_block(Vector3(0.3, 2.02, 0.0), Vector3(1.5, 0.14, 10.0), PAINT)
	for side: float in [-1.0, 1.0]:
		_block(Vector3(0.3, 2.02, side * 5.3), Vector3(1.5, 0.14, 0.6), TRIM)
		_rod(Vector3(0.3, 0.95, side * 0.55), Vector3(0.3, 1.98, side * 2.6), 0.06, 0.06, METAL)
	# Tail.
	_block(Vector3(-4.15, 1.52, 0.0), Vector3(0.9, 0.08, 3.4), PAINT)
	_block(Vector3(-4.25, 2.1, 0.0), Vector3(0.8, 1.15, 0.09), PAINT)
	_block(Vector3(-4.35, 2.76, 0.0), Vector3(0.6, 0.18, 0.1), TRIM)
	# Propeller.
	_rod(Vector3(2.5, 1.25, 0.0), Vector3(2.85, 1.25, 0.0), 0.2, 0.0, TRIM)
	_block(Vector3(2.58, 1.25, 0.0), Vector3(0.06, 1.9, 0.16), TIRE)
	# Wheels and their legs.
	for side: float in [-1.0, 1.0]:
		_rod(Vector3(-0.2, 0.9, side * 0.45), Vector3(-0.2, 0.26, side * 1.22), 0.07, 0.06, METAL)
		_wheel(Vector3(-0.2, 0.26, side * 1.3), 0.26)
	_rod(Vector3(1.85, 0.9, 0.0), Vector3(1.85, 0.2, 0.0), 0.06, 0.05, METAL)
	_wheel(Vector3(1.85, 0.2, 0.0), 0.2)


func _block(at: Vector3, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	_part(box, Transform3D(Basis(), at), color)


## A round bar from one point to another, which may be thinner at the far end.
func _rod(from: Vector3, to: Vector3, radius: float, end_radius: float, color: Color) -> void:
	var tube := CylinderMesh.new()
	tube.bottom_radius = radius
	tube.top_radius = end_radius
	tube.height = from.distance_to(to)
	tube.radial_segments = 12
	var lean := Basis(Quaternion(Vector3.UP, (to - from).normalized()))
	_part(tube, Transform3D(lean, (from + to) / 2.0), color)


func _wheel(at: Vector3, radius: float) -> void:
	_rod(at - Vector3(0.0, 0.0, 0.09), at + Vector3(0.0, 0.0, 0.09), radius, radius, TIRE)


func _part(mesh: PrimitiveMesh, place: Transform3D, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = place
	add_child(instance)
