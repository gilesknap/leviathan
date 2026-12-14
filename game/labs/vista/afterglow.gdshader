shader_type sky;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.,d.y);
	vec3 sun = normalize(vec3(.66,.185,-1.));
	float arc = distance(d,sun);
	vec3 c = mix(vec3(1.08,.38,.175),vec3(.225,.091,.154),smoothstep(.01,.38,h));
	c = mix(c,vec3(.009,.036,.092),smoothstep(.24,.76,h));
	float t = TIME*.002;
	vec2 p = d.xz/(.11+h)*vec2(.085,.16);
	float cloud = texture(grain,p+vec2(t,.27)).r;
	float silk = texture(grain,2.74*p+cloud*.11-vec2(t,.0)).r;
	float ash = cloud*.81+silk*.29;
	float rim = exp(-18.*abs(.52-ash));
	c = mix(c,vec3(.098,.046,.102)+.27*h,rim*.045+smoothstep(.49,.91,ash)*.55);
	c += vec3(.34,.14,.063)*rim*(1.-smoothstep(.12,.49,h));
	c += vec3(1.98,.81,.27)*exp(-6.2*arc);
	c += vec3(5.,3.,1.4)*(1.-smoothstep(.074,.076,arc));
	c *= 1.-.49*smoothstep(.52,.72,ash);
	COLOR = mix(vec3(.69,.27,.15),c*.71,smoothstep(.0,.07,h));
}
