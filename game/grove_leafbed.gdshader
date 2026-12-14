shader_type spatial;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	// The fibres grow away from the midrib on a runner, and fan out
	// radially on the pads. All grain stays attached to the mesh.
	bool runner = UV2.y > .5;
	float radius = length(UV);
	float angle = atan(UV.y, UV.x+.00001);
	float transverse = runner ? UV2.x : sin(8.*angle)*radius*.125;
	float distance_along = runner ? UV.x : radius;
	float field = texture(grain,point*.071).r;
	float cell = texture(grain,point*.36).r;
	float nap = texture(grain,point*2.7).r;
	float u = abs(transverse);
	float fork = distance_along-.83*u+.26*u*u+.14*field+.036*cell;
	float fibre = texture(grain,vec2(fork*1.2,transverse*.24)).r;
	float ridge = .5+.5*cos(fork*29.);
	float cord = pow(ridge,5.)*(1.-smoothstep(.025,.11,fwidth(fork)));
	float rib = 1.-smoothstep(.005,.095+fwidth(u),u);
	float edge = smoothstep(1.27,1.8,u);
	float relief = .039*field+.018*cell+.004*nap+.009*fibre+.006*cord+.018*rib;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	vec3 grad = a*dFdx(relief)+b*dFdy(relief);
	NORMAL = normalize(max(abs(det),.00000001)*NORMAL-sign(det)*grad);

	vec3 moss = mix(vec3(.002,.012,.023),vec3(.028,.129,.097),smoothstep(.13,.95,.53*field+.47*cell));
	moss *= .28+.67*nap+.79*fibre+.32*cord;
	moss += vec3(.1,.057,.012)*smoothstep(.64,.81,cell)*smoothstep(.46,.79,nap);
	moss = mix(moss,vec3(.11,.23,.125),.36*rib+.29*edge);
	float contact = runner ? 1. : .32+.68*smoothstep(.88,1.55,radius);
	// Small copper fibres catch the sun on either side of each vein.
	float gilt = 1.-smoothstep(.006,.018+fwidth(u),abs(u-.064));
	moss += vec3(.102,.062,.013)*gilt*smoothstep(.33,.66,fibre);
	ALBEDO = moss*contact;
	EMISSION = moss*.063*contact;
	ROUGHNESS = .67+.27*nap;
	SPECULAR = .1;
}
