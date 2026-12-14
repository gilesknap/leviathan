shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 p;

void vertex() {
	p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment() {
	float speck = texture(grain,p*.41).r;
	float pool = texture(grain,p*.07).r;
	// Mineral seams run along the slabs, fixed even as the tide rises.
	float strata = texture(grain,vec2(p.x*.83,p.y*.085)+.13*pool).r;
	float fleck = smoothstep(.61,.76,strata)*smoothstep(.5,.7,speck);
	float aa = clamp(fwidth(p.x),.001,.1);
	float groove = smoothstep(.47-aa,.49+aa,abs(fract(p.x)-.5));
	float polish = .76+.24*cos(2.094*floor(p.x));
	vec3 rock = mix(vec3(.011,.026,.058),vec3(.057,.13,.16),speck*pool);
	ALBEDO = (rock*(.71+.58*strata)+vec3(.17,.119,.082)*fleck)*polish*(1.-groove*.72);
	float shaft = exp(-.089*p.x*p.x)*smoothstep(1.6,4.2,p.y);
	EMISSION = vec3(.013,.12,.15)*shaft*(.23+.25*strata)*pool*polish;
	EMISSION += vec3(.033,.12,.16)*groove*.18;
	ROUGHNESS = .37+.39*speck-.18*fleck;
	METALLIC = .21;
}
