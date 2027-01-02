class_name Scenery
extends RefCounted
## Everything that stands on the ground, as a list of solid parts. The view draws
## them and the crash rules test against them, so what you see is what you can hit.
## Positions are in meters: east and north as in world.json, and height up.

enum Shape { BOX, CONE, BALL, GABLE }  ## a gable is a pitched roof

const SEED := 1981
const SPACING := 0.5  ## between the points that are tested along the wing and body

static var _parts: Array[Part] = []
static var _built_for: Dictionary = {}
static var _airplane: Array[Vector3] = []


class Part:
	var shape: Shape
	var kind: String  ## which paint it takes
	var called: String  ## what a crash report calls it
	var east: float
	var north: float
	var base: float  ## height of its underside
	var size: Vector3  ## across east, up, across north
	var tint := 0  ## which of several paints
	var along_east := false  ## which way a gable's ridge runs

	func _init(a_shape: Shape, a_kind: String, a_name: String, spot: Vector2, a_base: float, a_size: Vector3) -> void:
		shape = a_shape
		kind = a_kind
		called = a_name
		east = spot.x
		north = spot.y
		base = a_base
		size = a_size

	## Whether any of it could be within `reach` of a point given as (east, height, north).
	func near(point: Vector3, reach: float) -> bool:
		return (Vector2(point.x - east, point.z - north).length() <= Vector2(size.x, size.z).length() / 2.0 + reach
				and point.y >= base - reach and point.y <= base + size.y + reach)

	func holds(point: Vector3) -> bool:
		var up := point.y - base
		if up < 0.0 or up > size.y:
			return false
		var across := Vector2(point.x - east, point.z - north)
		match shape:
			Shape.CONE:
				return across.length() <= size.x / 2.0 * (1.0 - up / size.y)
			Shape.GABLE:
				var slope := 1.0 - up / size.y  # how much of the width is left this high
				return (absf(across.x) <= size.x / 2.0 * (1.0 if along_east else slope)
						and absf(across.y) <= size.z / 2.0 * (slope if along_east else 1.0))
			Shape.BALL:
				var flat := across.length() / (size.x / 2.0)
				var tall := up / (size.y / 2.0) - 1.0
				return flat * flat + tall * tall <= 1.0
		return absf(across.x) <= size.x / 2.0 and absf(across.y) <= size.z / 2.0


static func parts(world: Dictionary) -> Array[Part]:
	if _parts.is_empty() or not is_same(world, _built_for):
		_parts = _lay_out(world)
		_built_for = world
	return _parts


## Why the airplane has crashed into something, or nothing.
static func hit(state: AirplaneState, world: Dictionary) -> String:
	var points := _outline()
	var reach := 0.0
	for point in points:
		reach = maxf(reach, point.length())
	var middle := Vector3(state.position.y, -state.position.z, state.position.x)
	for part in parts(world):
		if not part.near(middle, reach):
			continue
		for point in points:
			var at := state.position + state.basis * point  # north, east, down
			if part.holds(Vector3(at.y, -at.z, at.x)):
				return "Hit %s." % part.called
	return ""


## Points over the airplane in body meters (x forward, y right, z down), close
## enough together that nothing standing can slip between them.
static func _outline() -> Array[Vector3]:
	if _airplane.is_empty():
		for i in range(-9, 6):  # nose to tail
			_airplane.append(Vector3(i * SPACING, 0.0, 0.0))
		for i in range(-11, 12):  # wingtip to wingtip, up on top
			_airplane.append(Vector3(0.3, i * SPACING, -0.8))
		_airplane.append(Vector3(-4.3, 0.0, -1.5))  # fin
		_airplane.append(Vector3(-4.15, -1.7, -0.4))  # tailplane tips
		_airplane.append(Vector3(-4.15, 1.7, -0.4))
		_airplane.append_array(FlightModel.WHEELS)
	return _airplane


static func _lay_out(world: Dictionary) -> Array[Part]:
	var made: Array[Part] = []
	var random := RandomNumberGenerator.new()
	random.seed = SEED
	var landmarks: Dictionary = world.landmarks
	var town: Dictionary = landmarks.town
	for row in 5:
		for column in 5:
			if random.randf() < 0.2:
				continue
			var spot: Vector2 = Vector2(town.east_m, town.north_m) + Vector2(column - 2, row - 2) * town.size_m / 5.0 \
					+ Vector2(random.randf_range(-20, 20), random.randf_range(-20, 20))
			var size := Vector3(random.randf_range(18, 40), random.randf_range(8, 16), random.randf_range(18, 40))
			var walls := Part.new(Shape.BOX, "wall", "a building", spot, 0.0, size)
			walls.tint = random.randi() % 4
			made.append(walls)
			made.append(_roof("roof", "a building", walls))
	var pad: Dictionary = world.pad
	var hangar := Vector2(pad.east_m - 5.0, pad.north_m - 60.0)  # out of the forward view
	var shed := Part.new(Shape.BOX, "hangar", "the hangar", hangar, 0.0, Vector3(30, 9, 22))
	made.append(shed)
	var shed_roof := _roof("hangar_roof", "the hangar", shed)
	shed_roof.along_east = false  # a gable end over the door, which faces the pad
	made.append(shed_roof)
	var tower: Dictionary = landmarks.water_tower
	var foot := Vector2(tower.east_m, tower.north_m)
	for leg: Vector2 in [Vector2(-5, -5), Vector2(5, -5), Vector2(-5, 5), Vector2(5, 5)]:
		made.append(Part.new(Shape.BOX, "leg", "the water tower", foot + leg, 0.0, Vector3(1.2, tower.height_m, 1.2)))
	made.append(Part.new(Shape.BALL, "tank", "the water tower", foot, tower.height_m - 1.0, Vector3(18, 14, 18)))
	# Clumps of trees: something with a known height, to judge a landing by.
	var clumps: Array[Vector2] = [Vector2(-300, 340), Vector2(700, 480), Vector2(1300, -420), Vector2(2400, 300),
			Vector2(-1100, -500), Vector2(300, -900), Vector2(-1900, 900), Vector2(1800, 1100)]
	for clump in clumps:
		for i in 14:
			var spot := clump + Vector2(random.randf_range(-70, 70), random.randf_range(-50, 50))
			made.append(Part.new(Shape.BOX, "trunk", "the trees", spot, 0.0, Vector3(1.2, 3.0, 1.2)))
			# Two tiers of branches, as (height of the underside, width, height).
			for tier: Vector3 in [Vector3(2.0, 8.0, 6.5), Vector3(5.0, 6.0, 6.0)]:
				var branches := Part.new(Shape.CONE, "tree", "the trees", spot, tier.x, Vector3(tier.y, tier.z, tier.y))
				branches.tint = i % 3
				made.append(branches)
	return made


## A pitched roof over some walls, its ridge along their longer side.
static func _roof(kind: String, called: String, walls: Part) -> Part:
	var spot := Vector2(walls.east, walls.north)
	var across := minf(walls.size.x, walls.size.z) + 2.0
	var size := Vector3(walls.size.x + 2.0, clampf(across * 0.22, 3.0, 7.0), walls.size.z + 2.0)  # with eaves
	var roof := Part.new(Shape.GABLE, kind, called, spot, walls.size.y, size)
	roof.along_east = walls.size.x > walls.size.z
	roof.tint = walls.tint  # its gable ends match the walls
	return roof
