class_name Shadows
extends RefCounted
## Where the sun throws shadows of the scenery, as a mask laid over the ground.
## Nothing standing moves, so it is worked out once, and the ground paints it into
## its own surface, where it can't flicker.

const TEXEL := 1.5  ## meters
const MARGIN := 4  ## empty texels around the edge, so nothing smears past it
const RING := 12  ## points around a cone or a ball

var image: Image  ## how much of each texel is in shadow; the first row is the south
var area: Rect2  ## the ground it covers: (west, south) and size, in meters


## `sun` is the way the light travels, in the view's axes: x east, y up, z south.
static func cast(parts: Array[Scenery.Part], sun: Vector3) -> Shadows:
	var made := Shadows.new()
	var outlines: Array[PackedVector2Array] = []
	var bounds := Rect2()
	for part in parts:
		var outline := _outline(part, sun)
		outlines.append(outline)
		for point in outline:
			bounds = Rect2(point, Vector2.ZERO) if bounds.size == Vector2.ZERO and bounds.position == Vector2.ZERO \
					else bounds.expand(point)
	bounds = bounds.grow(MARGIN * TEXEL)
	var width := ceili(bounds.size.x / TEXEL)
	var height := ceili(bounds.size.y / TEXEL)
	made.area = Rect2(bounds.position, Vector2(width, height) * TEXEL)
	var texels := PackedByteArray()
	texels.resize(width * height)
	for outline in outlines:
		_fill(texels, width, made.area.position, outline)
	made.image = Image.create_from_data(width, height, false, Image.FORMAT_L8, texels)
	made.image.generate_mipmaps()  # so far shadows don't sparkle
	return made


## How much of the ground at (east, north) is in shadow, from 0 to 1.
func at(east: float, north: float) -> float:
	if not area.has_point(Vector2(east, north)):
		return 0.0
	var texel := (Vector2(east, north) - area.position) / TEXEL
	return image.get_pixel(int(texel.x), int(texel.y)).r


## The shadow of one part, as (east, north) points around its edge. Every shape
## here is convex, so its shadow is the hull of where its surface points land.
static func _outline(part: Scenery.Part, sun: Vector3) -> PackedVector2Array:
	var landed := PackedVector2Array()
	var half := Vector2(part.size.x, part.size.z) / 2.0
	var foot := Vector2(part.east, part.north)
	# Meters east and north that the shadow moves for each meter of height.
	var slant := Vector2(sun.x, -sun.z) / -sun.y
	var drop := func(across: Vector2, up: float) -> void:
		landed.append(foot + across + slant * (part.base + up))
	match part.shape:
		Scenery.Shape.BOX:
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				drop.call(corner * half, 0.0)
				drop.call(corner * half, part.size.y)
		Scenery.Shape.GABLE:
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				drop.call(corner * half, 0.0)
			var ridge := Vector2(half.x, 0.0) if part.along_east else Vector2(0.0, half.y)
			drop.call(ridge, part.size.y)
			drop.call(-ridge, part.size.y)
		Scenery.Shape.CONE:
			drop.call(Vector2.ZERO, part.size.y)
			for i in RING:
				drop.call(Vector2.from_angle(TAU * i / RING) * half.x, 0.0)
		Scenery.Shape.BALL:
			for ring in range(1, 8):
				var tip := PI * ring / 8.0  # from the bottom to the top
				for i in RING:
					drop.call(Vector2.from_angle(TAU * i / RING) * half.x * sin(tip),
							part.size.y / 2.0 * (1.0 - cos(tip)))
	return Geometry2D.convex_hull(landed)


## Darkens the texels inside a convex outline, partly where it only partly covers.
static func _fill(texels: PackedByteArray, width: int, origin: Vector2, outline: PackedVector2Array) -> void:
	var points := PackedVector2Array()
	var low := INF
	var high := -INF
	for point in outline:
		var texel := (point - origin) / TEXEL
		points.append(texel)
		low = minf(low, texel.y)
		high = maxf(high, texel.y)
	for row in range(floori(low), ceili(high)):
		var covered: Dictionary[int, float] = {}
		for line: float in [row + 0.25, row + 0.75]:  # two passes, for soft edges
			var left := INF
			var right := -INF
			for i in points.size() - 1:  # the hull ends where it starts
				var a := points[i]
				var b := points[i + 1]
				if (a.y <= line) != (b.y <= line):
					var x := lerpf(a.x, b.x, (line - a.y) / (b.y - a.y))
					left = minf(left, x)
					right = maxf(right, x)
			if left > right:
				continue
			for column in range(floori(left), ceili(right)):
				var share := minf(right, column + 1.0) - maxf(left, float(column))
				covered[column] = covered.get(column, 0.0) + share / 2.0
		for column in covered:
			var at_index := row * width + column
			# Overlapping shadows are no darker than one.
			texels[at_index] = maxi(texels[at_index], roundi(covered[column] * 255.0))
