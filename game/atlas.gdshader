shader_type spatial;
render_mode cull_disabled, fog_disabled, specular_disabled;

// Borrow the local air colour, but let long silhouettes survive the thick
// short-range mist used for room props. No screen texture, clock or sky pass.
uniform vec3 mist : source_color;
uniform float density;
uniform vec3 lantern : source_color = vec3(0.);
varying vec3 stone;

void vertex() {
	stone = VERTEX;
	// UV.y is only set for filaments in the near mesh. Retract to the
	// centreline before dropping that draw call. No alpha sort or dither.
	float range = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz);
	VERTEX -= NORMAL * UV.y * smoothstep(82., 134., range);
}

void fragment() {
	float range = length(VERTEX);
	float clarity = exp(-density * range);
	float rim = pow(clamp(1. - abs(dot(NORMAL, VIEW)), 0., 1.), 3.);
	// The upper ridges pick up skylight. A much warmer return comes
	// through the thin edges from the coloured lanterns underneath.
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float sky = smoothstep(-.3, .95, n.y);
	float scatter = smoothstep(-.6, .3, -n.y) * (.14 + rim);
	float fold = sin(stone.y * 1.1 + sin(stone.x * .51 + stone.z * .24));
	float grain = sin(stone.z * 2.1 + .8 * fold + stone.x);
	float relief = (.09 * fold + .045 * grain) * (1. - smoothstep(40., 125., range));
	// Long growth lines wrap with each tapered section. Filter the fine
	// marks before they reach pixel scale during a pan.
	float arc = UV2.x * 31. + sin(UV2.y * .72 + UV2.x * 5.) + .54 * fold;
	float lines = (1. - smoothstep(.35, 2.1, fwidth(arc))) * pow(.5 + .5 * cos(arc), 5.);
	float pores = sin(stone.y * 19. + 2. * grain) * sin(dot(stone, vec3(21., 5., 11.)));
	relief += .055 * pores * (1. - smoothstep(6., 23., range));
	vec3 pigment = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = pigment * (.58 + relief + .29 * lines) * clarity;
	EMISSION = mist * (1. - clarity) + clarity * (pigment * (.07 + .19 * rim + UV.x)
		+ vec3(.009, .022, .023) * lines + vec3(.1, .055, .022) * rim);
	EMISSION += clarity * (lantern * scatter * (.16 + .23 * lines + relief)
		+ sky * pigment * vec3(.08, .14, .23));
	ROUGHNESS = .86;
}
