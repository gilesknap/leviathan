shader_type spatial;
render_mode cull_disabled;

uniform bool floor_petals = false;
uniform vec3 base : source_color = vec3(.09,.18,.38);
uniform vec3 rim : source_color = vec3(.21,1.,.85);

void vertex() {
	if (!floor_petals) {
		float t = UV.y;
		float a = TIME*1.63 + INSTANCE_CUSTOM.x*6.28 + MODEL_MATRIX[3].x;
		VERTEX.x += .14*t*t*sin(3.*t+a);
		VERTEX.z += .13*t*t*sin(4.*t+a*.72);
	}
}

void fragment() {
	vec2 q = UV;
	float t = q.y;
	float x = abs(q.x*2.-1.);
	float glow = 0.;
	if (floor_petals) {
		vec2 d = q-.5;
		float a = atan(d.y,d.x+0.00001);
		float radius = length(d)*2.;
		float lobe = .5+.5*cos(13.*a+2.*radius);
		x = lobe;
		t = radius * (.82+.18*lobe);
		glow = .72*smoothstep(.88,1.,max(abs(d.x),abs(d.y))*2.);
		glow += .8*exp(-40.*abs(radius-.2));
	}
	float pulse = floor_petals ? .5 : .5+.5*cos(t*12.-TIME*2.1);
	float vein = pow(.5+.5*cos(26.*x+3.*sin(t*4.)),8.);
	float edge = smoothstep(.87,1.,x);
	vec3 tint = mix(base,rim,clamp(.12+.65*t*t+.15*vein+.09*pulse,0.,1.));
	ALBEDO = tint;
	ROUGHNESS = .32;
	EMISSION = tint*(.24+.13*pulse+.19*vein)+rim*(glow+.38*edge+.75*pow(t,6.));
	if (floor_petals) {
		ALBEDO *= .26;
		EMISSION *= .22;
		ALPHA = 1.;
	} else {
		EMISSION *= .74;
		ALPHA = clamp(.36+.42*edge+.25*vein+.15*t,0.,1.);
	}
}
