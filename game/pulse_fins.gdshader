shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float phase;
uniform float angle;
uniform float swell;
varying float shimmer;

void vertex() {
	float id = float(INSTANCE_ID);
	float row = mod(id, 7.) - 3.;
	float seed = 2.4 * id;
	float a = angle + row * .18 + .14 * sin(seed);
	float stroke = 13. * phase + seed + swell * 2.4;
	vec3 forward = normalize(vec3(cos(a), .13 * cos(a * 3.), .32 * sin(a)));
	vec3 right = normalize(cross(forward, vec3(0.,1.,0.)));
	vec3 up = cross(right,forward);
	vec3 p = VERTEX;
	if (UV.x < 0.) {
		p.y += UV.y * .19 * sin(stroke - UV.y * 4.);
		p.x += UV.y * .16 * cos(stroke - UV.y * 3.);
	} else {
		p.y += .42 * pow(UV.x, 1.6) * sin(stroke - 1.8 * UV.x - UV.y);
	}
	p.y += p.x * (.42 * sin(a) + swell * .57);
	float spread = 1. - .45 * swell;
	vec3 center = vec3(5. * sin(a), .63 * sin(seed + 3. * phase) * spread,
		-1.6 * cos(a) + .94 * cos(seed) * spread);
	center.y += 1.35 * swell + .27 * sin(stroke);
	shimmer = .5 + .5 * cos(7. * phase - row * .75);
	VERTEX = center + (p.x * right + p.y * up - p.z * forward) * (.77 + .21 * sin(seed) + .18 * step(2.9, row));
}

void fragment() {
	float edge = 1. - smoothstep(.02, .16, UV.y);
	float rib = UV.x * 23. - UV.y * 3.;
	float vein = mix(pow(.5 + .5 * cos(rib), 4.), .27, smoothstep(.9, 3., fwidth(rib)));
	float flash = (.42 + .58 * shimmer) * swell;
	vec3 teal = vec3(.08, 1., .81);
	vec3 gold = vec3(1., .56, .16);
	vec3 fin = mix(vec3(.012, .095, .16), teal, .23 * vein + .12 * UV.x);
	fin += gold * (edge + .57 * (1. - smoothstep(.04, .21, UV.x)));
	// A dark eye spot with a pearl rim on each fin. Its rings fade
	// together once the whole marking is smaller than a few pixels.
	float mark = length((UV-vec2(.54,.47))*vec2(1.,.51));
	float resolve = 1.-smoothstep(.018,.085,fwidth(mark));
	float iris = 1.-smoothstep(.009,.023,abs(mark-.068));
	fin = mix(fin,vec3(.009,.018,.047),resolve*(1.-smoothstep(.05,.09,mark)));
	fin += mix(gold,teal,shimmer)*iris*resolve;
	fin += teal * flash * (.83 + 1.65 * vein);
	ALBEDO = UV.x < 0. ? mix(gold,teal,UV.y) * (.68 + 2. * flash) : fin;
}
