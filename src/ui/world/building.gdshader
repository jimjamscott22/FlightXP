// Walls and roofs. Windows and doors are painted on, so there is nothing extra to
// hit, and nothing to flicker against the wall.
shader_type spatial;

uniform int style = 0;              // 0 walls, 1 roof, 2 the hangar's walls
uniform vec3 paint : source_color;
uniform vec3 trim : source_color;   // a roof's gable ends
uniform vec3 glass : source_color;
uniform vec3 wood : source_color;
uniform vec3 size;                  // east, up, north (meters)

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

// How much of this pixel lies within `half_wide` of the middle, for clean edges.
float within(float from_middle, float half_wide, float soft) {
	return clamp((half_wide - abs(from_middle)) / soft + 0.5, 0.0, 1.0);
}

void fragment() {
	vec3 color = paint;
	if (style == 1) {
		if (abs(facing.y) < 0.1) {
			color = trim;
		}
	} else if (abs(facing.y) < 0.5) {
		bool end_on = abs(facing.x) > 0.5;
		float side = end_on ? at.z : at.x;   // meters along the wall, from its middle
		float wide = end_on ? size.z : size.x;
		float up = at.y + size.y / 2.0;      // meters above the ground
		float soft_side = max(fwidth(side), 0.01);
		float soft_up = max(fwidth(up), 0.01);
		if (style == 0) {
			// A window every 5 m along and every 4 m up, as many as fit.
			float columns = floor((wide - 2.0) / 5.0);
			float storeys = floor((size.y - 0.5) / 4.0);
			float along = side + columns * 2.5;
			float pane = within(mod(along, 5.0) - 2.5, 1.1, soft_side) * within(mod(up, 4.0) - 2.3, 0.9, soft_up);
			// Too far off to tell windows apart, the wall just darkens evenly.
			pane = mix(pane, 0.2, smoothstep(0.8, 2.5, max(soft_side, soft_up)));
			float there = step(0.0, along) * step(along, columns * 5.0) * step(up, storeys * 4.0);
			color = mix(color, glass, pane * there);
			if (facing.z > 0.5) {
				color = mix(color, wood, within(side, 1.2, soft_side) * within(up - 1.5, 1.6, soft_up));
			}
		} else if (facing.z < -0.5) {
			// The big door, facing the pad, with its panels.
			float door = within(side, wide * 0.36, soft_side) * within(up - 3.5, 3.7, soft_up);
			float seam = within(mod(side, 3.6) - 1.8, 0.12, soft_side);
			color = mix(color, mix(paint * 0.55, paint * 0.3, seam), door);
		}
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
