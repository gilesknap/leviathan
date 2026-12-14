shader_type spatial;
render_mode fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform float wind;

void vertex() {
	float phase = TIME*.81+VERTEX.z*.09+VERTEX.x*.15;
	VERTEX.xz += vec2(sin(phase),cos(phase)) * wind * UV.y * UV.y;
}

void fragment() {
	float t = UV.y;
	float u = abs(UV.x);
	float fibre = texture(grain,vec2(UV.x*.9,t*.21)).r;
	float nap = texture(grain,UV*vec2(3.6,1.8)).r;
	float crease = 38.*(UV.x*(1.33-.57*t)+.16*fibre);
	float ribs = .5+.5*cos(crease);
	float ridge = pow(ribs,4.)*(1.-smoothstep(.3,2.3,fwidth(crease)));
	float pleat = t-.15*u+.032*fibre;
	float thread = pow(.5+.5*sin(pleat*139.),12.)*(1.-smoothstep(.009,.041,fwidth(pleat)));
	float rim = smoothstep(.8,1.,u);
	vec3 velvet = mix(vec3(.052,.002,.024),tint.rgb,smoothstep(.13,.92,t));
	float relief = .003*fibre+.001*nap+.001*ridge+.0006*thread;
	vec3 a = cross(dFdy(VERTEX),NORMAL);
	vec3 b = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),a);
	NORMAL = normalize(max(abs(det),.00000001)*NORMAL-sign(det)*(a*dFdx(relief)+b*dFdy(relief)));
	velvet *= .24+.61*fibre+.55*nap+.25*ridge;
	vec3 gold = vec3(1.,.37,.049);
	float pollen = smoothstep(.67,.83,nap)*smoothstep(.36,.84,t);
	float edge = .58*rim+.11*thread+.13*ridge+pollen;
	// Keep the tall, backlit crown legible through the low mist.
	float haze = .56*smoothstep(13.,128.,length(VERTEX));
	ALBEDO = velvet*(1.-haze);
	ROUGHNESS = .53+.24*nap;
	EMISSION = mix(velvet*(.26+.82*wind)+gold*edge*t,vec3(.042,.081,.121),haze);
}
