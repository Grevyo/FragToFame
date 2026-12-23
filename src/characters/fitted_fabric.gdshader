shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 fabric : source_color;
uniform vec4 trim : source_color;
uniform int style;
uniform float sleeve;

float band(float x, float width) {
	return 1.0 - smoothstep(width - 0.001, width + 0.001, abs(x));
}

void fragment() {
	// Undeformed coordinates in body heights keep seams fixed while limbs bend.
	float x = abs(UV.x);
	float y = UV.y;
	float z = UV2.x;
	float mark = 0.0;
	if (style < 5) {
		float neck = 0.853 - max(0.0, 0.030 - x * 0.45) * smoothstep(0.0, 0.05, z);
		if (y < 0.526 || y > neck || x > sleeve) discard;
		mark = max(band(y - neck, 0.008), band(x - sleeve, 0.009));
		if (style == 1) {
			mark = max(mark, max(band(UV.x, 0.002) * step(0.0, z), band(y - 0.74, 0.008)));
			mark = max(mark, band(y - 0.724, 0.002));
		} else if (style == 2) {
			mark = max(mark, step(0.107 - (y - 0.73) * 0.35, x));
		} else if (style == 3 || style == 4) {
			float stripe = y - 0.677 - (style == 3 ? x * 0.56 : UV.x * 0.77);
			mark = max(mark, max(band(stripe, 0.019), band(stripe + 0.029, 0.003)));
			if (x > 0.15) mark = max(mark, band(x - sleeve + 0.025, 0.004));
		}
	} else if (style < 7) {
		if (y < 0.054 || y > 0.563) discard;
		if (style == 6 && x > 0.065) mark = max(band(z, 0.005), band(z + 0.012, 0.002));
	} else {
		if (y > (style == 9 ? 0.115 : 0.081)) discard;
		mark = 1.0 - step(0.016, y);
		if (style != 7) mark = max(mark, band(y + z * 0.32 - 0.046, 0.006));
	}
	ALBEDO = mix(fabric.rgb, trim.rgb, mark);
	ROUGHNESS = 0.82;
	SPECULAR = 0.17;
}
