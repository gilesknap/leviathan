shader_type sky;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.,d.y);
	vec3 c = mix(vec3(.77,.48,.225),vec3(.051,.27,.38),smoothstep(.0,.45,h));
	c = mix(c,vec3(.022,.088,.25),smoothstep(.42,1.,h));
	float sun = distance(d,normalize(vec3(-.53,1.02,-1.)));
	vec2 plane = d.xz/(h+.14);
	float tuft = texture(grain,plane*.12).r;
	float ribbon = texture(grain,plane*vec2(.07,.32)+.12*tuft).r;
	float cloud = smoothstep(.4,.71,ribbon*.72+tuft*.28)*smoothstep(.02,.16,h);
	c = mix(c,vec3(.89,.55,.32)*(.69+.38*tuft),.59*cloud);
	c += vec3(1.,.62,.22)*(.11/(.097+sun*sun*7.)+2.1*(1.-smoothstep(.063,.067,sun)));
	COLOR = mix(vec3(.006,.037,.068),c,smoothstep(-.28,.14,d.y));
}
