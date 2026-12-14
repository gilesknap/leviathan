shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float time;
uniform float pitch = 0.;
varying vec3 local;

void vertex() {
	local = VERTEX;
	// Pennants have negative emission codes. Only the free ends lift.
	if (pitch == 0. && UV.x < 0.) {
		float t = UV2.y;
		VERTEX.y += .055 * t * sin(2.2 * time - t + local.x * .32);
	}
}

void fragment() {
	vec3 dye = pow(COLOR.rgb, vec3(2.2));
	float rim = pow(1. - abs(dot(VIEW, NORMAL)), 3.);
	float light = abs(UV.x);
	float grain;
	if (pitch > 0.) {
		// Static fibres across the boards. Fade grooves before they alias.
		vec2 p = UV2;
		float edge = abs(UV.x);
		// On the flowering branch the joints sweep outward like leaf
		// veins. Wider plates overlap in scallops on the high ridge.
		float curve = pitch > 2. ? cos(edge * 5.) * .24 : (pitch > 1. ? edge * .84 : 0.);
		float row = p.y / pitch + curve;
		float end = fract(row);
		float seam = min(end, 1. - end);
		float fw = fwidth(p.y) / pitch;
		float joint = 1. - smoothstep(.009, .016 + fw, seam);
		float board = floor(row);
		float ring = 7. * sin(p.x * .87 + board) + 54. * end;
		float fibre = sin(ring + .7 * sin(2.7 * p.x + board));
		grain = .87 + (.13 * cos(board * 5.) + .065 * fibre - .41 * joint)
			* (1. - smoothstep(.03, .38, fw));
		float stud = length(vec2((edge - .82) * 3., (end - .5) * pitch));
		float rivet = (1. - smoothstep(.032, .052 + fw, stud)) * (1. - smoothstep(.04,.2,fw));
		float band = smoothstep(.77, .79, edge) - smoothstep(.86, .88, edge);
		dye = mix(dye, vec3(.73,.37,.12), band * .61);
		dye = mix(dye, vec3(1.,.68,.21), rivet);
		light = .18 + rivet * .7;
	} else {
		light *= 1. + .12 * sin(time * 1.7 + local.y - local.z * .3);
		float fold = dot(local, vec3(.72,.33,.54)) + sin(local.y * 2.);
		grain = .84 + .11 * sin(fold) + .09 * cos(UV2.x * 27. + fold);
	}
	ALBEDO = dye * grain;
	ROUGHNESS = .91;
	EMISSION = dye * (light + .15 * rim) * grain;
}
