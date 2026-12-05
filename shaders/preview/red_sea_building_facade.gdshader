shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform int finish = 0;
uniform vec4 tint : source_color;
uniform sampler2D grain : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D micro_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_roughness : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 world_n;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float bay_value(vec2 p) {
	vec3 h = fract(p.xyx*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void fragment() {
	vec3 n = normalize(world_n);
	bool cap = abs(n.y) > .72;
	vec3 u = cap ? normalize(vec3(1.,0.,0.) - n*n.x) : normalize(vec3(n.z,0.,-n.x));
	vec3 v = normalize(cross(n,u));
	vec2 p = vec2(dot(world,u),dot(world,v));
	float meter_footprint = max(fwidth(p.x),fwidth(p.y));
	float readable_grain = 1.-smoothstep(.24,1.4,meter_footprint);
	bool masonry = finish == 3 || finish == 5;
	bool sheet_metal = finish == 1 || finish == 2;
	vec2 uv = p/(masonry ? 1.5 : (sheet_metal ? 32. : 24.));
	vec3 scan = texture(grain,uv).rgb;
	float grain_value = dot(scan,vec3(.299,.587,.114));
	vec2 micro = (texture(micro_normal,uv).xy*2.-1.)*mix(.37,1.,readable_grain);
	float tooth = clamp(.80+.96*grain_value,.82,1.33);
	vec3 color = tint.rgb;
	vec2 relief = micro*.14;
	float rough = .86;
	float metallic = .025;
	float specular = .08;
	if (finish == 0 && !cap) {
		// Glazing is installed in continuous stacks. A wide cover cap and a
		// mechanical spandrel divide every fourth bay and fourth floor.
		vec2 bay = p/vec2(3.15,3.78);
		float vertical = max(city_window_coverage(bay.x,.5,.045),
				city_window_coverage(bay.x*.25,.125,.040));
		float transom = city_window_coverage(bay.y,.08,.075);
		float spandrel = city_window_coverage(bay.y*.25,.21,.071);
		float run = bay_value(vec2(floor(bay.x),0.));
		float pane = bay_value(floor(bay));
		vec3 glass = mix(vec3(.016,.029,.043), color*.69, .24+.43*run+.17*pane);
		// Along the height, warmer spandrel glass and cool panes respond
		// differently to the existing sky; their frames also shed rain.
		glass = mix(glass,glass*vec3(.56,.57,.52),spandrel);
		float framing = max(vertical,transom);
		color = mix(glass,vec3(.044,.054,.053)*tooth,framing);
		float cap_light = city_window_coverage(bay.x*.25,.104,.020);
		vec3 cover = vec3(.081,.099,.108)*(.83+.31*run);
		color = mix(color,cover,.69*cap_light);
		relief = micro*.064 + vec2(cap_light*.22,transom*.12);
		rough = mix(.38+.14*pane,.81,framing);
		specular = mix(.36,.12,framing);
		metallic = .04;
	} else if (sheet_metal && cap) {
		// Tarred service roofs and the sheltered underside of overhanging decks.
		// A weathered roof and a folded metal soffit receive very different light.
		bool roof = n.y > 0.;
		float lap = city_window_coverage(p.x / 1.12,.50,.035);
		color *= roof ? (.27 + .15 * grain_value) * (1. - .27 * lap) : .38;
		rough = roof ? .95 : .80;
		relief = micro * .16 + vec2(roof ? .12 * lap : 0.,0.);
	} else if (finish == 1 || (finish == 0 && cap)) {
		vec2 panel = p / vec2(4.6,6.2);
		float upstand = city_window_coverage(panel.x,.5,.041);
		float bed = city_window_coverage(panel.y,.1,.033);
		float coat = bay_value(floor(panel));
		float drainage = bay_value(vec2(floor(panel.x),floor(panel.y/3.)));
		float seam = city_window_coverage(panel.x,.56,.073);
		float runoff = seam * smoothstep(.39,.83,drainage)
			* (1. - smoothstep(.15,.86,fract(-panel.y + .1)));
		float chalk = smoothstep(.21,.78,grain_value) * (.34 + .66 * coat);
		float steel_section = city_window_coverage(panel.y*.25,.014,.045);
		float casing = city_window_coverage(panel.x*.25,.05,.041);
		color *= (.59 + .29*grain_value + .45*coat)
			* (1. - .43*max(upstand,bed) - .24*steel_section);
		color = mix(color, vec3(.091,.113,.128)*(.59+.49*coat), casing*.43);
		color = mix(color, color * vec3(.49,.43,.36),runoff*.81);
		// A shallow bend at the turned flange catches only grazing light.
		float flange = city_window_coverage(panel.x,.476,.029)-city_window_coverage(panel.x,.528,.029);
		relief = micro * (.06 + .20*chalk) + vec2(flange*.37,bed*.14);
		rough = clamp(.53 + .27*chalk + .16*texture(metal_roughness,uv).r,.54,.93);
		metallic = .06;
		specular = mix(.22,.09,chalk);
	} else if (finish == 2) {
		// Corrugations, overlapping sheets and runoff run in the same
		// direction. The broader sheets remain legible from the lookout.
		float roll = p.x/.46;
		float rib = cos(6.283185*roll)*(1.-smoothstep(.16,.74,fwidth(roll)));
		vec2 sheet = p/vec2(2.86,6.15);
		float lap = city_window_coverage(sheet.x,.46,.061);
		float horizontal = city_window_coverage(sheet.y,.16,.035);
		float zinc = bay_value(floor(sheet));
		float dry = smoothstep(.39,.78,grain_value*.47+.53*zinc);
		float oxide = dry * (.24+.76*city_window_coverage(sheet.x,.51,.15))
			* (.45+.55*(1.-fract(-sheet.y+.16)));
		float eave = city_window_coverage(sheet.y*.33,.04,.039);
		color *= (.58+.31*grain_value+.44*zinc+.11*rib)*(1.-.44*max(horizontal,lap)-.23*eave);
		color = mix(color, color * vec3(.63,.44,.32),oxide*.83);
		relief += vec2(.49*rib+.18*lap,.11*horizontal);
		rough = .60 + .12*texture(metal_roughness,uv).r + .22*dry;
		metallic = mix(.18,.035,dry);
		specular = mix(.25,.08,dry);
	} else if (masonry) {
		float masonry_batch = bay_value(floor(p/vec2(7.2,8.6)));
		vec3 mineral = mix(vec3(.16,.117,.095),vec3(.34,.276,.227),masonry_batch);
		color *= (.21+.85*scan) * (.69+.37*masonry_batch);
		color = mix(color, mineral*vec3(.80,.88,.94),.18);
		relief = micro * .69;
		rough = .97;
		metallic = 0.;
		specular = .055;
		if (finish == 3 && !cap) {
			// Brick piers flank recessed banks of four steel-sash lights.
			// Blind bays and sill courses break up the long factory fronts.
			vec2 bay = p/vec2(7.8,12.3);
			float blind = step(.78,bay_value(floor(bay)+vec2(7.,13.)));
			float opening = city_window_coverage(bay.x,.50,.32)
					* city_window_coverage(bay.y,.64,.16) * (1.-blind);
			float sill = city_window_coverage(bay.x,.5,.35)
					* city_window_coverage(bay.y,.451,.018) * (1.-blind);
			vec2 sash = vec2((bay.x-.18)*6.25,(bay.y-.48)*9.375);
			float metal = max(city_window_coverage(sash.x,0.,.055),
					city_window_coverage(sash.y,0.,.075));
			float pier = city_window_coverage(bay.x,.035,.082);
			float coat = bay_value(vec2(floor(bay.x),floor(bay.y*.5)));
			float coping = city_window_coverage(bay.y,.17,.046);
			color *= (.80+.32*coat)*(1.-.27*pier-.22*coping);
			float drain = city_window_coverage(bay.x,.69,.11) * (1.-blind)
				* smoothstep(.04,.43,fract(bay.y))*(1.-smoothstep(.43,.52,fract(bay.y)));
			color *= mix(vec3(1.),vec3(.45,.46,.39),drain*coat);
			vec3 pane = mix(vec3(.020,.036,.041),vec3(.042,.065,.070),
					bay_value(floor(sash)));
			color = mix(color,mix(pane,vec3(.017,.019,.018),metal),opening);
			vec3 sill_stone = mix(vec3(.091,.088,.081),vec3(.17,.153,.129),coat);
			color = mix(color,sill_stone,sill*.84);
			relief = mix(relief,vec2(metal*.10,sill*.29),opening);
			relief.y += .17*sill-.12*coping;
			rough = mix(rough,.44,opening*(1.-metal));
		}
	} else {
		float joins = city_window_coverage(p.x/1.09,.50,.038);
		color *= (.58+grain_value*1.75)*(1.-.29*joins);
		relief += vec2(.19*joins,0.);
		rough = .96;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n+relief.x*u+relief.y*v));
	ALBEDO = color;
	METALLIC = metallic;
	SPECULAR = specular;
	ROUGHNESS = rough;
}
