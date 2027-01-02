// Everything flat, painted in one surface so nothing flickers against anything else.
shader_type spatial;
render_mode unshaded;

const int SHAPES = 64;

uniform vec4 areas[SHAPES];           // east, north, half east, half north (meters)
uniform vec3 area_colors[SHAPES] : source_color;
uniform int area_count = 0;
uniform vec4 marks[SHAPES];           // painted on the runway
uniform int mark_count = 0;
uniform vec3 lake;                    // east, north, radius
uniform vec2 runway;                  // length, half width
uniform vec3 grass : source_color;
uniform vec3 water : source_color;
uniform vec3 paint : source_color;
uniform sampler2D shadows : filter_linear_mipmap, repeat_disable;
uniform vec4 shadow_area;             // west, south, wide, deep (meters)

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How much of this pixel the rectangle covers, so edges stay clean far away.
float covers(vec2 point, vec2 soft, vec4 rect) {
	vec2 inside = clamp((rect.zw - abs(point - rect.xy)) / soft + 0.5, 0.0, 1.0);
	return inside.x * inside.y;
}

void fragment() {
	vec2 point = vec2(at.x, -at.z);
	vec2 soft = max(fwidth(point), vec2(0.01));

	// A patchwork of farmland gives a sense of height and speed.
	vec2 patch_cell = floor(point / 380.0);
	float shade = fract(sin(dot(patch_cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 color = grass * (0.93 + 0.12 * shade);

	float shore = (lake.z - distance(point, lake.xy)) / max(soft.x, soft.y) + 0.5;
	color = mix(color, water, clamp(shore, 0.0, 1.0));

	for (int i = 0; i < area_count; i++) {
		color = mix(color, area_colors[i], covers(point, soft, areas[i]));
	}

	if (point.x > -5.0 && point.x < runway.x + 5.0 && abs(point.y) < runway.y + 2.0) {
		for (int i = 0; i < mark_count; i++) {
			color = mix(color, paint, covers(point, soft, marks[i]));
		}
		// The dashed centerline, clear of the numbers at both ends.
		if (point.x > 130.0 && point.x < runway.x - 130.0) {
			float along = mod(point.x, 60.0);
			float dash = covers(vec2(along, point.y), soft, vec4(15.0, 0.0, 15.0, 0.45));
			color = mix(color, paint, dash);
		}
	}
	// The mask's edges are empty, so ground beyond it reads as sunlit.
	color *= 1.0 - 0.35 * texture(shadows, (point - shadow_area.xy) / shadow_area.zw).r;
	ALBEDO = color;
}
