shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float clock;
uniform float answer;
uniform vec2 gaze;

float fibre(vec2 p) { return texture(grain,p).r; }

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 view = mat3(INV_VIEW_MATRIX)*VIEW;
	if (dot(n,view)<0.) n = -n;
	vec3 ray = reflect(-view,n);
	vec2 p = UV - gaze - view.xy*.085;
	float r = length(p);
	float a = atan(p.y,p.x);
	vec2 polar = vec2(a/TAU,r);
	float curl = fibre(polar*vec2(3.,.23));
	float stria = fibre(polar*vec2(9.,.49)+.075*curl);
	float dust = fibre(p*1.7);
	float flame = fibre(polar*vec2(2.,.34)+.047*stria);
	float radius = length(p*vec2(1.43,.94))+.025*stria;
	float pupil = .47 + .024*sin(clock*.65) - answer*.135;
	float iris = smoothstep(pupil,pupil+.025,radius);
	float ring = radius - pupil + .12*(flame-.5);
	float gold = smoothstep(.07,.95,flame*.55+stria*.66+.22*curl);
	vec3 amber = mix(vec3(.13,.022,.01),vec3(2.9,.82,.112),gold*gold);
	vec3 jade = mix(vec3(.001,.029,.051),vec3(.08,1.05,.72),stria*stria*1.5);
	vec3 color = mix(amber,jade,smoothstep(.44,.85,r+.34*flame-.33*answer));
	color *= .42 + .9*stria + .25*sin(ring*48.+curl*9.);
	color += vec3(2.9,1.32,.22)*exp(-abs(ring-.075)*23.)*gold;
	color += vec3(.12,1.27,1.04)*answer*exp(-abs(r-.88)*12.);
	color += vec3(2.,1.22,.45)*smoothstep(.65,.8,dust)*gold;
	color *= 1.-smoothstep(.8,1.04,r+.05*curl);
	color += vec3(.09,.24,.22)*exp(-abs(r-1.015)*45.);
	color = mix(vec3(.003,.006,.014),color,iris);
	float shade = 1.-smoothstep(.67,1.,UV2.y);
	color *= .16 + .84*shade;
	color *= (.44+.39*answer)*(.78-.23*sin(4.*UV.y));
	// A wet second surface carries the moving horizon over both pupil and iris.
	float sky = smoothstep(-.11,.16,ray.y+.26*fibre(ray.xy));
	float glare = max(0.,dot(ray,normalize(vec3(.54,.41,1.))));
	float haze = fibre(ray.xy*vec2(.48,1.22)+clock*.002);
	color += sky*mix(vec3(.14,.19,.25),vec3(.015,.036,.09),smoothstep(.13,.75,ray.y))*(.07+.58*haze);
	color += vec3(1.,.72,.4)*(3.7*pow(glare,220.)+6.*pow(glare,1300.)+.24*pow(glare,14.));
	color += vec3(.09,.37,.36)*pow(max(0.,1.-dot(n,view)),3.);
	ALBEDO = color;
}
