shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float blink;
uniform float wave;
uniform vec2 caller;
uniform vec2 partner;
uniform vec4 origins;
varying vec3 pos;
varying float ripple;
varying float near_pair;
varying float sleeping;
varying vec2 strata;

void vertex() {
	pos = VERTEX;
	VERTEX.y -= UV2.x * blink;
	sleeping = smoothstep(.035,.49,abs(UV2.x))*blink;
	// The heavier upper lid droops into a valley over the cheek.
	float sag = UV2.x*UV2.x*.052;
	VERTEX.y -= sag*blink;
	strata = vec2(pos.x,pos.y-UV2.x-sag);
	// Sliding lids must clear the spherical lens at *every* intermediate pose.
	if (UV2.x != 0.) {
		float x = pos.x+7.;
		float y = VERTEX.y-5.7-.115*x;
		float cap = -19.66-.33*x-.0462*x*x-.099*y*y;
		VERTEX.z = max(VERTEX.z + abs(UV2.x)*blink*.35,cap);
		float fold = strata.y*3.8+2.*sin(UV.x*.52)+.46*sin(UV.x*1.7);
		VERTEX.z += sleeping*(.37+.19*cos(fold)+.08*sin(fold*2.6+UV.x)+.066*sin(.76*clock+pos.x*.43));
	}
	float d = min(distance(pos.xz, caller), distance(pos.xz, partner));
	near_pair = 1.0-smoothstep(.25,2.6,d);
	float phase = clock*1.23 + pos.x*.53 + pos.z*.74;
	float dist_a = distance(pos, vec3(origins.x,0.,origins.y));
	float dist_b = distance(pos, vec3(origins.z,0.,origins.w));
	float line = min(abs(dist_a-wave),abs(dist_b-wave));
	ripple = exp(-.46*line*line);
	VERTEX.x += UV2.y * (.5+.48*sin(phase)+.35*sin(phase*.42+pos.y)+near_pair*sign(pos.x));
	VERTEX.z += UV2.y * .45*sin(phase*.69+pos.y*.51);
	VERTEX.y += UV2.y * (.28*cos(phase)+ripple);
}

float field(vec2 p) { return texture(grain, p).r; }

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n,VIEW)<0.) n = -n;
	vec3 world_n = mat3(INV_VIEW_MATRIX)*n;
	vec2 st = mix(UV*vec2(.083,.028),strata*vec2(.027,.072),smoothstep(.035,.49,abs(UV2.x)));
	float pools = field(st*.62);
	float veins = field(st + vec2(.14*pools,.0));
	float thread = field(st*vec2(7.,3.) + .16*veins);
	float salt = field(UV*.86);
	float rib = sin(veins*23.+thread*4.+pools*11.);
	float nacre = smoothstep(.66,.9,thread*.6+veins*.4);
	float freckles = smoothstep(.67,.76,salt)*smoothstep(.46,.68,pools);
	float light = field(pos.xz*.042+pos.yy*.019+vec2(.018,-.009)*clock);
	float caustic = pow(max(0.,1.-abs(light-.53)*8.),3.);
	float gloss = .021*thread+.01*salt+.006*rib;
	// Derivatives of the height field in view space, so seams need no tangent data.
	vec3 a = cross(dFdy(VERTEX), n);
	vec3 b = cross(n, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	vec3 grad = a*dFdx(gloss)+b*dFdy(gloss);
	NORMAL = normalize(max(abs(det),.000001)*n-sign(det)*grad*.62);
	float edge = pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
	vec3 tint = COLOR.rgb;
	// Pigment bands and mineral terraces travel with the folded skin.
	float cleft = strata.y*3.8+2.*sin(UV.x*.52)+.46*sin(UV.x*1.7)+2.8*(thread-.5);
	float terrace = .5+.5*cos(cleft);
	vec3 basalt = mix(vec3(.014,.023,.063),vec3(.031,.18,.18),terrace);
	basalt += vec3(.095,.049,.024)*smoothstep(.35,.69,veins);
	tint = mix(tint,basalt,sleeping*.94);
	vec3 skin = tint*(.35+.72*veins+.56*pools+.10*rib);
	skin += (.14*nacre+.22*freckles)*vec3(.72,.46,.22);
	float foot = length(pos.xz-partner);
	float contact = 1.-.78*exp(-foot*foot*7.)*(1.-smoothstep(.5,1.,abs(pos.y)));
	ALBEDO = skin * contact;
	ROUGHNESS = .38 + .2*salt;
	SPECULAR = .105 * contact;
	METALLIC = .12;
	float fire = 1.-COLOR.a;
	vec3 life = mix(tint,vec3(.07,.85,.72),ripple*.51);
	float shimmer = .68+.32*sin(clock*1.76+pos.x*.88+pos.y*.83+pos.z);
	EMISSION = life * fire * (1.04*shimmer + near_pair*1.18 + ripple*1.42);
	float fault = pow(terrace,15.)*smoothstep(.54,.81,veins);
	float seam = exp(-16.*abs(UV.y-.18));
	float ember = .72+.28*sin(.87*clock+.44*pos.x);
	EMISSION += sleeping*ember*vec3(.99,.37,.064)*(.7*fault+.46*seam)*(1.+3.*ripple);
	EMISSION += sleeping*vec3(.023,.43,.38)*smoothstep(.57,.79,salt)*smoothstep(.46,.62,pools);
	EMISSION += vec3(.008,.044,.076)*edge*(.36+1.2*veins);
	EMISSION += vec3(.013,.074,.082)*caustic*(1.-smoothstep(-.15,.32,world_n.y))*(.26+.74*veins);
	EMISSION += vec3(.01,.29,.26)*ripple*(nacre+.12+freckles*2.);
}
