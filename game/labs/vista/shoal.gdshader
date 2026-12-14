shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform float answer;
varying float heat;

void vertex() {
	float id = float(INSTANCE_ID);
	float phase = (clock*6.4+id*7.)-abs(VERTEX.z)*3.;
	VERTEX.y += abs(VERTEX.z)*.78*sin(phase);
	VERTEX.z += .14*pow(max(0.,-VERTEX.x),2.)*sin(phase*.87);
	heat = .38+.28*sin(phase)+answer*2.5;
}

void fragment() {
	if (dot(NORMAL,VIEW) < 0.) NORMAL = -NORMAL;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .29;
	EMISSION = COLOR.rgb*(1.-COLOR.a)*heat;
}
