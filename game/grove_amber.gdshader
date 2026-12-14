shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float side;
uniform float warmth;
uniform bool interior;
varying vec3 p;

void vertex(){
	p = VERTEX*2.;
}

void fragment(){
	if (FRONT_FACING == interior || p.x*side<0.) discard;
	vec3 n = normalize(p);
	float v = dot(VIEW,NORMAL);
	float rim = 1.-clamp(abs(v),0.,1.);
	// Comb the fibres around a clear lenticular window. Project each
	// hemisphere from the split, so the grain has no longitude seam.
	vec2 q = n.xy;
	float grain1 = texture(grain,q*vec2(.62,.31)).r;
	float grain2 = texture(grain,q*vec2(2.6,1.4)).r;
	float vein = sin(47.*n.x + 4.*n.y + sin(9.*n.y) + 3.*grain1);
	float comb = pow(abs(vein),12.);
	float fleck = smoothstep(.73,.86,grain2)*smoothstep(.49,.73,grain1)*smoothstep(.29,.77,length(q));
	float fringe = smoothstep(.31,.98,length(q*vec2(1.08,.94))+.22*(grain1-.5));
	float limb = smoothstep(.18,.95,rim);
	float patch = 1.-smoothstep(.12,.43,length((q-vec2(side*.49,.1))*vec2(1.,.67)));
	float glow = warmth*patch*(.8+.2*sin(5.*TIME));
	vec3 reflection = reflect(-VIEW,NORMAL);
	float gleam = max(0.,dot(normalize(VIEW+vec3(-.72,.82,.28)),NORMAL));
	float canopy = texture(grain,reflection.xy*vec2(.41,.19)).r;
	float sky = smoothstep(.47,.82,reflection.y+.38*(canopy-.5))*smoothstep(.31,.69,n.y);
	vec3 honey = mix(vec3(.71,.09,.008),vec3(1.92,.51,.063),grain1);
	honey *= .63+.61*grain2+.64*comb*fringe;
	vec3 hue = mix(honey,vec3(.38,.028,.015),limb);
	hue += vec3(1.,.54,.114)*(1.08*limb+3.*fleck+1.1*glow);
	hue = mix(hue,vec3(.38,.041,.009),smoothstep(.73,.98,rim));
	hue += vec3(1.,.89,.62)*(.36*pow(gleam,26.)+1.9*pow(gleam,246.));
	hue += vec3(.39,.52,.64)*sky*canopy;
	ALBEDO = hue;
	ALPHA = clamp(.037+.12*sky+.65*fringe+.24*limb+fleck+.46*glow+.62*pow(gleam,36.),0.,1.);
	if (interior) {
		ALBEDO = honey*.49;
		ALPHA = .94;
	}
}
