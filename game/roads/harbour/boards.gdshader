shader_type spatial;
render_mode cull_disabled;
uniform vec3 wood : source_color;
uniform float span;

// Cut across the grain. Everything, including the waxed edge, travels
// in board coordinates on the moving car.
void fragment(){
	float row = UV.y * 2.3;
	float dye = fract(sin(floor(row) * 132.1) * 432.9);
	float growth = 27. * row + 2. * sin(UV.x * 3. + dye) + sin(UV.x + row);
	float seam = smoothstep(.43, .49, abs(fract(row) - .5));
	float groove = (.5 + .5 * sin(growth)) * (1. - smoothstep(.4, 4., fwidth(growth)));
	float band = span - abs(UV.x);
	float bronze = 1. - smoothstep(.038, .06, abs(band - .31));
	float pin = 1. - smoothstep(.025, .044, length(vec2(band - .17, (fract(row) - .5) * .43)));
	float inlay = max(bronze, pin);
	ALBEDO = mix(wood * (.66 + dye * .33 + groove * .17) * (1. - seam * .67),vec3(.74,.32,.11),inlay);
	EMISSION = vec3(.38,.135,.035)*inlay;
	METALLIC = .58 * inlay;
	ROUGHNESS = .83 - .32 * inlay;
}
