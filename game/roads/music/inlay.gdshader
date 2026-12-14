shader_type spatial;
render_mode cull_disabled;

uniform int pattern;

// Dry end grain, dovetailed panels and flush brass. UVs are in metres.
float stroke(float d, float width) {
	float aa = max(.0001, fwidth(d));
	return 1. - smoothstep(width - aa, width + aa, abs(d));
}

void fragment() {
	float x = abs(UV.x);
	float rim = UV2.x - x;
	float run = UV.y - .25*x;
	float board = floor(run);
	float wood = sin(5.*UV.y + 11.*board + 2.*sin(UV.x * 3.));
	float grain = sin(86.*run + wood*2.) * (1.-smoothstep(.01,.08,fwidth(run)));
	float joint = stroke(fract(run)-.5,.009);
	float brass = stroke(rim-.19,.105) + stroke(rim-.44,.016);
	float pin = length(vec2(rim-.19,fract(run)-.5));
	float guiding = max(stroke(pin-.052,.018),stroke(rim-.19,.012));
	// Crossed ribbons, woven strands, then the graduations of the dial.
	if (pattern == 0) {
		brass += stroke(x-abs(.32*sin(UV.y*1.32)),.023);
	} else if (pattern == 1) {
		brass += stroke(x-.064,.011) + stroke(abs(fract(run*.25)-.5)*4.+x-.48,.033);
	} else {
		float tick = step(x,.14 + .29*step(.8,fract(UV.y*.4)));
		brass += tick*stroke(fract(UV.y*2.)-.5,.026) + stroke(x-.49,.016);
	}
	vec3 base = pow(COLOR.rgb,vec3(2.2)) * (.78 + .09*wood + .05*grain + .11*sin(board*5.));
	ALBEDO = mix(base*(1.-.72*joint),vec3(.72,.34,.12),clamp(brass,0.,1.));
	EMISSION = .17*ALBEDO + vec3(1.,.54,.18)*guiding*.87;
	ROUGHNESS = .81;
}
