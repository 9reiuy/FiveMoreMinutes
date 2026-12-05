shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D aggregate : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D aggregate_roughness : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D form_skin : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D form_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 dry_cement : source_color = vec4(.56,.52,.45,1.);
uniform float bay_length = 11.4;
uniform float lift_height = 3.75;
uniform float vertical_joint = 1.0;
uniform float scan_width = 2.4;
uniform float formwork = .6;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float pour_seed(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float mineral_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 q = fract(p);
	q = q * q * (3. - 2. * q);
	return mix(mix(pour_seed(i), pour_seed(i + vec2(1.,0.)), q.x),
		mix(pour_seed(i + vec2(0.,1.)), pour_seed(i + 1.), q.x), q.y);
}

vec3 relief_in_world(vec2 slope_x, vec2 slope_y, vec2 slope_z, vec3 weight, vec3 signs) {
	return vec3(0., slope_x.y, -signs.x * slope_x.x) * weight.x +
		vec3(slope_y.x, 0., -signs.y * slope_y.y) * weight.y +
		vec3(signs.z * slope_z.x, slope_z.y, 0.) * weight.z;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 facing = sign(n);
	vec3 weight = pow(abs(n), vec3(4.));
	weight /= dot(weight, vec3(1.));
	vec2 plane_x = vec2(-facing.x * world_pos.z, world_pos.y);
	vec2 plane_y = vec2(world_pos.x, -facing.y * world_pos.z);
	vec2 plane_z = vec2(facing.z * world_pos.x, world_pos.y);
	vec2 grit_x = plane_x / scan_width;
	vec2 grit_y = plane_y / scan_width;
	vec2 grit_z = plane_z / scan_width;
	vec3 grains = texture(aggregate, grit_x).rgb * weight.x +
		texture(aggregate, grit_y).rgb * weight.y + texture(aggregate, grit_z).rgb * weight.z;
	float grit = dot(grains, vec3(.30,.59,.11));
	vec3 grit_relief = relief_in_world(
		texture(aggregate_normal, grit_x).rg * 2. - 1.,
		texture(aggregate_normal, grit_y).rg * 2. - 1.,
		texture(aggregate_normal, grit_z).rg * 2. - 1., weight, facing);
	float roughness = texture(aggregate_roughness, grit_x).r * weight.x +
		texture(aggregate_roughness, grit_y).r * weight.y + texture(aggregate_roughness, grit_z).r * weight.z;

	// Cast courses follow the face of the battered wall. Use the cap projection
	// only on nearly horizontal surfaces, where the boards turn with the cap.
	float formed_face = 1. - smoothstep(.895,.985,abs(n.y));
	vec3 board_weight = weight * vec3(1.,1. - .98*formed_face,1.);
	board_weight /= dot(board_weight,vec3(1.));
	vec2 board_x = plane_x / vec2(7.4, 5.6);
	vec2 board_y = plane_y / vec2(5.4, 5.6);
	vec2 board_z = plane_z / vec2(7.4, 5.6) + vec2(.26,.13);
	vec3 cast_skin = texture(form_skin, board_x).rgb * board_weight.x +
		texture(form_skin, board_y).rgb * board_weight.y + texture(form_skin, board_z).rgb * board_weight.z;
	vec3 cast_relief = relief_in_world(
		texture(form_normal, board_x).rg * 2. - 1.,
		texture(form_normal, board_y).rg * 2. - 1.,
		texture(form_normal, board_z).rg * 2. - 1., board_weight, facing);
	float skin_value = dot(cast_skin,vec3(.30,.59,.11));

	const vec3 run = vec3(.627,0.,.779);
	float station = dot(world_pos,run);
	float y = world_pos.y;
	vec2 face = vec2(station,y);
	float spread = mineral_noise(face * vec2(.063,.093));
	float weather = mineral_noise(face * vec2(.147,.20));
	float pitting = mineral_noise(face * vec2(.63,.78));
	float chipped = smoothstep(.48,.81,spread*.24+weather*.31+pitting*.45);
	float exposed = mix(.35,.12,formwork) + (1. - .45*formwork)*chipped*.58;

	float lift_coord = (y+.31) / lift_height;
	float lift = floor(lift_coord);
	float panel_coord = station / bay_length + .27 * mod(lift,2.) + .08 * mineral_noise(vec2(lift,.43));
	float panel_seed = pour_seed(vec2(floor(panel_coord),lift));
	float lift_dist = (fract(lift_coord + .5)-.5) * lift_height;
	float seal_dist = (fract(panel_coord + .5)-.5) * bay_length;
	float broken_seam = mineral_noise(vec2(station*.41,lift*.73));
	lift_dist += .075*(broken_seam-.5);
	float aa_y = clamp(fwidth(y)*.68,.016,.56);
	float aa_x = clamp(fwidth(station)*.61,.019,.72);
	float joint_width = mix(.065,.145,broken_seam);
	float joint = (1.-smoothstep(joint_width*.38,joint_width+aa_y,abs(lift_dist)))
		* min(1.,(joint_width+.095)/aa_y) * formed_face;
	float seal = (1.-smoothstep(.055,.174+aa_x,abs(seal_dist)))
		* min(1.,.24/aa_x) * vertical_joint * formed_face;
	float settlement = mineral_noise(vec2(station*.71,lift*1.8));
	float edge_spall = (1.-smoothstep(.038,.24+aa_y,abs(lift_dist+.22)))
		* smoothstep(.44,.83,settlement*.70+pitting*.30) * formed_face;
	float course_tone = mix(1., .90+.16*panel_seed,formed_face*(.65+.35*formwork));

	vec3 binder = dry_cement.rgb * mix(.68+.84*skin_value,.54+1.09*grit,exposed);
	binder *= (.79+.31*spread+.16*weather) * course_tone;
	float chalk = mineral_noise(face*vec2(.232,.167)+vec2(26.6,9.3));
	float exposed_binder = smoothstep(.34,.75,spread*.47+chalk*.36+pitting*.17);
	binder *= mix(vec3(.73,.84,.87),vec3(1.24,1.18,1.11),exposed_binder);
	float repairs = smoothstep(.67,.86,spread*.73+weather*.27);
	binder = mix(binder,binder*vec3(1.23,1.14,1.0),repairs*formed_face*.64);
	binder *= 1. - (.31+.12*broken_seam)*joint - .31*seal;
	binder = mix(binder,binder*vec3(1.38,1.32,1.24),edge_spall*.68);

	// The form-tie recess cuts across the dry binder. Only the surviving
	// fixings have a narrow wash beneath them.
	float tie_pitch = bay_length / 5.0;
	float tie_cell = station / tie_pitch + .38*mod(lift,2.);
	float tie_run = (fract(tie_cell+.5)-.5) * tie_pitch;
	float tie_hash = pour_seed(vec2(floor(tie_cell+.5),lift));
	float below_tie = lift_height * .73 - fract(lift_coord)*lift_height;
	float recess = (.093+.048*tie_hash);
	float tie_aa = max(aa_x,aa_y);
	float cavity = (1.-smoothstep(recess*.5,recess+tie_aa,length(vec2(tie_run,below_tie))))
		* min(1.,recess/tie_aa) * smoothstep(.43,.72,tie_hash) * formed_face;
	float trickle_width = .15+.31*weather;
	float drip = smoothstep(.64,.88,tie_hash) * smoothstep(.06,.38,below_tie)
		* (1.-smoothstep(.76+1.03*spread,1.58+1.67*spread,below_tie))
		* (1.-smoothstep(.045,trickle_width+aa_x,abs(tie_run+.20*(weather-.5))))
		* formed_face * mix(.37,1.,1.-abs(n.y));
	float damp_run = smoothstep(.56,.79,
		mineral_noise(face*vec2(.25,.072))*.76+weather*.24) * formed_face;
	binder *= (1.-.49*cavity-.30*drip) * mix(vec3(1.),vec3(.57,.69,.71),damp_run*.74);

	// Salt survives in small cracks above mottled splash damage, with no
	// continuous bright strip along the base.
	float spray = mineral_noise(face*vec2(.34,.39)+vec2(7.6,3.3));
	float wet_top = .48+2.75*mineral_noise(vec2(station*.12,2.7))+.75*spray;
	float damp = (1.-smoothstep(wet_top-.94,wet_top+.73,y)) * (.55+.35*spray);
	float salt = smoothstep(.64,.80,.49*pitting+.51*spray) *
		(1.-smoothstep(.21,.91,abs(y-wet_top-.49))) * formed_face;
	binder *= mix(vec3(1.),vec3(.53,.61,.59),damp);
	binder = mix(binder,binder*vec3(1.35,1.32,1.24),salt*.54);

	// Rain-drenched dark basalt-concrete & organic vertical rainfall runoff sheets (BR2049 Seawall style)
	float rain_streak = mineral_noise(vec2(station * .34, y * .034)) * .58
		+ mineral_noise(vec2(station * .88, y * .076) + vec2(4.2, 1.9)) * .42;
	float rain_curtain = smoothstep(.44, .82, rain_streak) * formed_face;
	binder *= vec3(.43, .52, .63);
	binder *= mix(vec3(1.0), vec3(.58, .68, .76), rain_curtain * .56);

	vec3 slope = mix(cast_relief*1.43,grit_relief*1.67,exposed);
	vec3 tangent_up = vec3(0.,1.,0.) - n*n.y;
	vec3 tangent_run = run - n*dot(n,run);
	vec3 joint_normal = tangent_up*sign(lift_dist)*joint*.36 +
		tangent_run*sign(seal_dist)*seal*.24;
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n + slope - n*dot(n,slope) + joint_normal));
	ALBEDO = binder;
	AO = 1. - .20*joint - .14*cavity;
	AO_LIGHT_AFFECT = .52;
	float wet_skin = clamp(damp*(1.-.42*exposed)+damp_run*.28+drip*.28+rain_curtain*.46, 0., 1.);
	// Satin rain-soaked stone/concrete sheen (dramatic vertical rain streaks without chrome-white clipping!)
	ROUGHNESS = mix(.80+.13*roughness, .36+.22*roughness, wet_skin);
	SPECULAR = mix(.18, .38, wet_skin);

	// Delicate, sparse, razor-thin embedded megawall inspection slits strictly on the colossal
	// mid-far steep upper seawall faces (z < -255m, y > 24m, abs(n.y) < 0.32 — keeping the entire
	// near/mid hero seawall above OHI, sloped ramps, ribs, and balconies completely clean & monumental!)
	float mid_far_wall = 1.0 - smoothstep(-320.0, -252.0, world_pos.z);
	float steep_wall = 1.0 - smoothstep(0.20, 0.33, abs(n.y));
	float slit_zone = steep_wall * smoothstep(22.0, 32.0, y) * smoothstep(-0.08, 0.36, -n.x + 0.30 * n.z) * mid_far_wall;
	vec3 slit_emission = vec3(0.0);
	if (slit_zone > 0.01) {
		// Fine micro-slit grid: 1.75m x 3.10m bays, ~8% sparse inhabited clusters (92% brooding dark megawall!)
		vec2 wgrid = vec2(station / 1.75, y / 3.10);
		vec2 wcell = floor(wgrid);
		vec2 wf = fract(wgrid);
		vec2 cluster_id = floor(wcell / vec2(6.0, 4.0));
		float cluster_on = step(0.76, pour_seed(cluster_id + vec2(3.1, 7.7)));
		float row_gallery = step(0.93, pour_seed(vec2(wcell.y, 19.4))) * step(0.55, pour_seed(vec2(floor(wcell.x / 5.0), wcell.y)));
		float pane_seed = pour_seed(wcell + vec2(11.3, 29.1));
		float pane_on = max(cluster_on * step(0.68, pane_seed), row_gallery * step(0.52, pane_seed));
		vec2 w_aa = clamp(fwidth(wgrid) * 0.85, vec2(0.012), vec2(0.24));
		float slot_x = smoothstep(0.22 - w_aa.x, 0.22 + w_aa.x, wf.x) * (1.0 - smoothstep(0.78 - w_aa.x, 0.78 + w_aa.x, wf.x));
		float slot_y = smoothstep(0.45 - w_aa.y, 0.45 + w_aa.y, wf.y) * (1.0 - smoothstep(0.54 - w_aa.y, 0.54 + w_aa.y, wf.y));
		float bezel_x = smoothstep(0.14, 0.20, wf.x) * (1.0 - smoothstep(0.80, 0.86, wf.x));
		float bezel_y = smoothstep(0.39, 0.44, wf.y) * (1.0 - smoothstep(0.55, 0.60, wf.y));
		float slot_mask = slot_x * slot_y * pane_on;
		ALBEDO *= 1.0 - 0.55 * bezel_x * bezel_y * pane_on * slit_zone;
		float warm_slot = step(0.84, pour_seed(cluster_id + vec2(41.2, 5.9)));
		vec3 slot_col = mix(vec3(0.46, 0.76, 0.94), vec3(0.92, 0.68, 0.40), warm_slot * 0.72);
		float slot_power = (0.20 + 0.34 * pour_seed(wcell + vec2(2.7, 53.3))) * (1.0 + 0.30 * row_gallery);
		slit_emission = slot_col * slot_mask * slot_power * slit_zone;
	}

	// Organic crimson tide under-bounce strictly where the Red Sea laps the seaward seawall toe
	float water_front = (1.0 - smoothstep(10.0, 17.5, world_pos.x)) * (1.0 - smoothstep(-88.0, -72.0, world_pos.z));
	float sea_facing = smoothstep(-0.10, 0.72, -n.x) * (1.0 - smoothstep(0.4, 3.8 + 1.4 * spray, y)) * water_front;
	float up_rim = smoothstep(0.24, 0.96, n.y);
	float edge_fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.0);
	EMISSION = slit_emission
		+ vec3(0.0085, 0.0010, 0.0016) * sea_facing * (0.25 + 0.75 * wet_skin) * (0.5 + 0.5 * spray)
		+ vec3(0.0032, 0.0054, 0.0082) * edge_fresnel * (0.16 + 0.84 * up_rim);
}
