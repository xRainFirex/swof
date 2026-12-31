shader_type canvas_item;
// SWOS-style backdrop: deep blue field with a wireframe globe, drawn at native
// pixel resolution with a light checker dither.

uniform vec2 size = vec2(360.0, 640.0);
uniform vec4 base_col : source_color = vec4(0.02, 0.04, 0.34, 1.0);
uniform vec4 globe_col : source_color = vec4(0.05, 0.10, 0.52, 1.0);
uniform vec4 line_col : source_color = vec4(0.14, 0.24, 0.74, 1.0);

void fragment() {
	vec2 p = floor(UV * size) + 0.5;
	vec2 c = vec2(size.x * 0.5, size.y * 0.44);
	// Portrait: by the width (as before). Landscape (PC): kept inside the
	// height, so the globe sits in the screen as in SWOS.
	float R = min(size.x * 0.62, size.y * 0.42);
	vec2 d = (p - c) / R;
	float r = length(d);
	vec3 col = base_col.rgb * (0.8 + 0.35 * (1.0 - abs(UV.y - 0.45) * 1.6));
	if (r < 1.0) {
		float z = sqrt(1.0 - r * r);
		float tilt = 0.35;
		vec3 n = vec3(d.x, d.y * cos(tilt) - z * sin(tilt), d.y * sin(tilt) + z * cos(tilt));
		float lon = atan(n.x, n.z);
		float lat = asin(clamp(n.y, -1.0, 1.0));
		float stp = 3.14159 / 8.0;
		float gl = abs(fract(lon / stp + 0.5) - 0.5) * stp * cos(lat);
		float gt = abs(fract(lat / stp + 0.5) - 0.5) * stp;
		float w = 0.9 / R / max(z, 0.3);
		col = globe_col.rgb * (0.7 + 0.4 * z);
		if (gl < w || gt < w) {
			col = line_col.rgb * (0.75 + 0.35 * z);
		}
	}
	if (abs(r - 1.0) < 1.2 / R) {
		col = line_col.rgb;
	}
	if (mod(p.x + p.y, 2.0) < 1.0) {
		col *= 0.93;
	}
	COLOR = vec4(col, 1.0);
}
