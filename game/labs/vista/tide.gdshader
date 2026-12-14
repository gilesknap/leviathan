shader_type spatial;
render_mode unshaded;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 pos;

void vertex() {
	VERTEX.y += .26*sin(dot(VERTEX.xz,vec2(.23,.65))+TIME*1.25) + .12*cos(.8*VERTEX.x-TIME);
	pos = VERTEX;
}

void fragment() {
	vec2 p = pos.xz*vec2(.014,.036);
	float a = texture(grain,p+vec2(.012,-.033)*TIME).r;
	float b = texture(grain,p.yx*.67+vec2(.021,.014)*TIME).r;
	vec2 chop = vec2(a,b)-.5;
	vec2 swell = vec2(cos(dot(pos.xz,vec2(.23,.65))+TIME*1.25),sin(.8*pos.x-TIME));
	vec3 n = normalize(vec3(.43*chop.x+.082*swell.y,1.,.64*chop.y-.145*swell.x));
	vec3 ray = reflect(-(mat3(INV_VIEW_MATRIX)*VIEW),n);
	float fire = max(0.,dot(ray,normalize(vec3(.66,.185,-1.))));
	float edge = exp(-5.*abs(ray.y));
	vec3 sea = mix(vec3(.001,.024,.06),vec3(.025,.19,.202),a*b*1.5);
	vec3 light = mix(vec3(.055,.074,.12),vec3(.39,.18,.16),edge);
	vec3 gold = vec3(1.,.44,.123);
	light += gold*(.6*pow(fire,24.)+1.7*pow(fire,110.)+8.*pow(fire,960.));
	ALBEDO = sea + light*(.25+.72*edge);
}
