shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2DArray coachwork : source_color, filter_nearest_mipmap_anisotropic;
uniform sampler2D enamel_grain : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D pressed_metal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
instance uniform float livery : hint_range(0.0, 1.0) = .4;
varying flat vec2 fitting;
varying vec3 local_normal;
varying vec3 local_pos;

void vertex() {
	fitting = UV2;
	local_normal = NORMAL;
	local_pos = VERTEX;
}

void fragment() {
	float panel = dot(texture(coachwork,vec3(UV,round(fitting.y))).rgb,vec3(.26,.58,.16));
	int part = int(round(fitting.x));
	float upper = smoothstep(-.25,.90,local_normal.y);
	vec3 paint = mix(vec3(.26,.40,.44),vec3(.53,.54,.48),smoothstep(.05,.48,livery));
	paint = mix(paint,vec3(.49,.22,.08),smoothstep(.55,.89,livery));
	// The bus and van use point UVs on plain-painted faces. Project the press
	// grain in vehicle space as a second layer, independent of the livery UVs.
	vec3 axis = abs(normalize(local_normal));
	vec2 sheet = axis.y > max(axis.x,axis.z) ? local_pos.xz :
		(axis.x > axis.z ? local_pos.zy : local_pos.xy);
	vec3 brush = textureLod(enamel_grain,sheet/2.,max(4.,textureQueryLod(enamel_grain,sheet/2.).x)).rgb;
	vec3 coat = paint*(.42 + .87*panel)*(.8+dot(brush,vec3(.24,.47,.29))*.72);
	float relief = .39;
	float shut_edge = 0.;
	if (axis.x>.75 && (part==0 || part==8) && local_pos.y<.31) {
		// A stamped door edge throws a slight lip on each side of the seal.
		// It merges into the paint naturally outside the resolving distance.
		float along = local_pos.z/1.52+.14;
		float edge = (fract(along+.5)-.5)*1.52;
		float footprint = max(.006,fwidth(local_pos.z));
		float groove = 1.-smoothstep(.014,.033+footprint*.35,abs(edge));
		groove *= 1.-smoothstep(.04,.20,footprint);
		coat *= 1.-.55*groove;
		shut_edge = sign(edge)*groove*.86;
	}
	ROUGHNESS = .62;
	SPECULAR = .23;
	ALBEDO = coat;
	if (part == 8 || part == 9) {
		ALBEDO *= part == 8 ? .65 : .31;
		ROUGHNESS = .81;
	} else if (part == 1) {
		ALBEDO = vec3(.031,.065,.080)*(.80 + .32*panel);
		float saloon = smoothstep(.22,.66,livery);
		float side_window = clamp(abs(local_normal.x),0.,1.);
		float section = .70+.30*cos(floor((local_pos.z+.15)/1.6)*2.92);
		EMISSION = mix(vec3(.034,.099,.127),vec3(.138,.103,.064),saloon)
			*(.77+.34*upper+.90*side_window*section)*(.75+.35*panel);
		ROUGHNESS = .31;
		relief = .035;
	} else if (part >= 2 && part <= 7) {
		ALBEDO = vec3(.037,.043,.044)*(.85+panel*.25);
		relief = .06;
		if (part == 3) { EMISSION = vec3(2.40,2.53,2.37); }
		if (part == 5) { EMISSION = vec3(1.73,.18,.085); }
		if (part == 6) { EMISSION = vec3(1.29,.54,.16); }
	}
	// Some original city hulls have no stored tangents. Recover the panel
	// axes from their UVs so all four models receive the brushed relief.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 du = dFdx(sheet), dv = dFdy(sheet);
	vec3 px = cross(dy,NORMAL), py = cross(NORMAL,dx);
	vec3 tangent = px*du.x + py*dv.x;
	vec3 bitangent = px*du.y + py*dv.y;
	float inv_length = inversesqrt(max(1.e-10,max(dot(tangent,tangent), dot(bitangent,bitangent))));
	vec2 grain = textureLod(pressed_metal,sheet/2.,max(4.,textureQueryLod(pressed_metal,sheet/2.).x)).rg*2.-1.;
	vec2 slope = relief*3.1*grain + vec2(shut_edge,0.);
	NORMAL = normalize(NORMAL + inv_length*(slope.x*tangent + slope.y*bitangent));
}
