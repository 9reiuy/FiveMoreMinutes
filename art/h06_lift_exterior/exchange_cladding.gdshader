shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"
#include "res://shaders/dream3d/surface_relief.gdshaderinc"

// The rings are modelled in metres. UV follows the actual length of the curtain wall.
uniform sampler2DArray cladding : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray room_faces : source_color, filter_nearest_mipmap_anisotropic, repeat_disable;
uniform bool glazing = true;
uniform bool street_frontage = false;
uniform float floor_pitch = 3.65;
uniform float occupancy = 0.49;
uniform float address = 2.0;
uniform int window_type = 0;
uniform float window_power = 1.0;
uniform float roof_finish = 1.0;
uniform int finish_type : hint_enum("Curtain panel", "Cast concrete", "Painted steel", "Bitumen", "Zinc", "Enamel") = 0;
uniform vec4 finish_tint : source_color = vec4(1.0);
// Tarred roofs and shuttered walls on the unlit side of the lock.
uniform float night_shelter : hint_range(0.0, 1.0) = 0.0;
uniform float maintenance_wear : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lamp_colour : source_color = vec4(1.0);
uniform float lamp_power = 0.0;
uniform bool occupied_gallery = false;
varying vec3 metres;
varying vec3 local_normal;
varying vec3 eye_at_pane;

float room_noise(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

// The scan is packed as luminance, tangent normal XY, roughness. UV follows
// each actual face, including the return faces of the cornices and lamp caps.
vec3 relief_normal(vec3 normal, vec3 position, vec2 uv, vec2 slope) {
	vec3 across = cross(dFdy(position), normal);
	vec3 up = cross(normal, dFdx(position));
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 tangent = across * dx.x + up * dy.x;
	vec3 bitangent = across * dx.y + up * dy.y;
	float scale = inversesqrt(max(max(dot(tangent,tangent),dot(bitangent,bitangent)), 1.0e-12));
	return normalize(normal + scale*(tangent*slope.x + bitangent*slope.y));
}

// Place the slopes either side of the existing cladding seam in metres.
float recessed_seam(vec2 panels, vec2 span, float shoulder) {
	vec2 distance_to_seam = abs(fract(panels - vec2(.052, .036) + .5) - .5) * span;
	vec2 half_gap = vec2(.027, .029) * span;
	vec2 resolved = 1.0 - smoothstep(vec2(shoulder), (half_gap + shoulder) * 2.0, fwidth(panels) * span);
	vec2 recess = (1.0 - smoothstep(half_gap, half_gap + shoulder, distance_to_seam)) * resolved;
	return max(recess.x, recess.y);
}

void vertex(){
	metres = VERTEX;
	local_normal = NORMAL;
	if (street_frontage) {
		vec3 eye = (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX,1.)).xyz) * mat3(MODEL_MATRIX);
		eye_at_pane = vec3(dot(eye,TANGENT), eye.y, dot(eye,NORMAL));
	}
}

// Single-storey curtain wall. Each lease contains several separately framed lights.
// Recessed blinds and a strip of ceiling sit behind the outer glass.
vec3 occupied_front(vec2 site, vec3 eye, out float glass, out float spandrel) {
	// Finer high-density skyscraper micro-window grid (Ref 1 & Ref 7)
	float module = window_type == 1 ? 1.18 : (window_type == 2 ? 0.96 : 1.32);
	vec2 grid = site / vec2(module, floor_pitch * 0.86) + vec2(address * .17, 0.);
	vec2 cell = floor(grid);
	float row = cell.y;
	float wing = floor((cell.x + address) / 13.);
	float lease_width = window_type == 2 ? 6. : (window_type == 1 ? 3. : 4.);
	float suite_x = (grid.x + mod(address, 3.)) / lease_width;
	float group = floor(suite_x);
	float suite = room_noise(vec2(group, row) + address);
	float circuit = room_noise(vec2(wing, floor(row / 4.)) + address * 1.71);
	float pane = room_noise(cell + vec2(address, 23.7));
	float mech = city_window_coverage((grid.y + floor(address)) / 12., .045, .043);
	// Irregular full-floor dark mechanical louver bands breaking up repetitive office stacks
	float plant_band = step(0.86, room_noise(vec2(floor((row + address) / 4.0), address * 3.17)))
			* step(0.5, fract((row + address) * 0.25) * 4.0);
	float atrium_floor = step(0.935, room_noise(vec2(row, address * 4.31 + 1.9)));
	float frame_width = window_type == 1 ? .34 : .435;
	float aperture = city_window_coverage(grid.x, .5, mix(frame_width, 0.47, atrium_floor));
	float opening_height = window_type == 1 ? .175 : (window_type == 2 ? .120 : .162);
	float opening = aperture * city_window_coverage(grid.y, .53, mix(opening_height, 0.26, atrium_floor));
	glass = opening * (1. - mech) * (1.0 - plant_band * 0.88);
	spandrel = city_window_coverage(grid.y, .16, .085) + max(mech, plant_band) * .55;

	vec2 slope = eye.xy / max(eye.z, .001);
	vec2 recess = grid - clamp(slope, vec2(-2.), vec2(2.)) * .42 / vec2(module, floor_pitch * 0.86);
	float blind_drop = .07 + .19 * suite;
	float blind = city_window_coverage(recess.y, .79 - blind_drop * .5, blind_drop * .5);
	float ceiling = city_window_coverage(recess.y, .53 + opening_height * .67, .028);
	float transom = 1. - .72 * city_window_coverage(grid.y, .655, .015);
	float jamb = .65 + .35 * city_window_coverage(recess.x, .5, .405);

	float on = smoothstep(occupancy - .04, occupancy + .15, suite * .73 + circuit * .27);
	// Several panes share one lease. Electrical circuits leave dark wings and floors.
	float floor_shift = room_noise(vec2(row,address + 8.3));
	float lit = max(on * (.71 + .29 * pane) * (.18 + .82 * smoothstep(.14,.68,floor_shift)), atrium_floor * 0.72);
	// Subtle defective fluorescent flicker on ~2% of panes for organic city life
	float flicker_id = step(0.978, pane);
	float flicker = mix(1.0, 0.45 + 0.55 * step(0.0, sin(TIME * (6.0 + suite * 9.0) + cell.x * 3.1)), flicker_id);
	lit *= flicker;
	float footprint = max(fwidth(grid.x), fwidth(grid.y));
	// Average individual room switches as they become subpixel during travel.
	lit = mix(lit, max(.02, .92 - occupancy) * (.29 + .25 * circuit), smoothstep(.38, 1.12, footprint));
	float warm = smoothstep(.70, .96, room_noise(vec2(wing, floor(row / 2.)) + address));
	float teal_lab = step(0.89, room_noise(vec2(group * 1.7, row) + address * 2.4)) * (1.0 - warm);
	vec3 light = mix(vec3(.44,.66,.78), vec3(.88,.64,.40), warm);
	light = mix(light, vec3(.38,.86,.74), teal_lab * 0.75);
	// Registered against the rooms, not the building AABB: a ceiling, desk or blind
	// stays behind the same row of mullions as the lift passes the wall.
	float slice = floor(suite * 23.99);
	vec2 room_uv = vec2(fract(suite_x + (recess.x - grid.x) / lease_width),
			clamp(.5 - (fract(recess.y) - .53) / (2. * opening_height), .015,.985));
	vec3 back_wall = textureGrad(room_faces, vec3(room_uv,slice),
			vec2(dFdx(recess.x)/lease_width,-dFdx(recess.y)/(2.*opening_height)),
			vec2(dFdy(recess.x)/lease_width,-dFdy(recess.y)/(2.*opening_height))).rgb;
	float wash = dot(back_wall,vec3(.213,.715,.072));
	float shade = window_type == 2 ? .10 : .27;
	float transmission = mix(.67, .93, smoothstep(.77, .96, suite));
	return glass * transmission * window_power * lit * transom * jamb * (1. - .69 * blind)
			* (light * (shade + .81 * ceiling + .51 * wash) + back_wall * .48);
}

void fragment() {
	bool horizontal = abs(local_normal.y) > .70;
	vec2 site = horizontal ? metres.xz : UV;
	float bay_width = window_type == 1 ? 3.10 : (window_type == 2 ? 1.55 : 2.20);
	vec2 bay = vec2(site.x/bay_width,site.y/(floor_pitch * 0.86));
	vec2 finish_uv = site / vec2(12.0, 14.0);
	vec2 panel_span = vec2(5.6, floor_pitch * 0.86);
	vec3 base = horizontal ? vec3(.038,.055,.065) : vec3(.018,.028,.040);
	float scan_layer = 1.0;
	float roughness = .72;
	float metal = .064;
	float relief = .27;
	float seams = .27;
	if (finish_type == 1) {
		// Cast sections with darker release marks below the cold joints.
		scan_layer = 0.0;
		finish_uv = site / vec2(10.0, 13.6);
		panel_span = vec2(6.8, floor_pitch * 1.2);
		base = vec3(.063,.069,.069);
		roughness = .84;
		metal = 0.0;
		relief = .45;
	} else if (finish_type == 2) {
		finish_uv = site / vec2(7.8, 12.7);
		panel_span = vec2(2.1, 6.4);
		base = vec3(.030,.047,.057);
		roughness = .72;
		metal = .12;
		relief = .38;
	} else if (finish_type == 3) {
		scan_layer = 0.0;
		finish_uv = site / vec2(8.6, 11.7);
		panel_span = vec2(13.0, 2.38);
		base = vec3(.025,.029,.035);
		roughness = .93;
		metal = 0.0;
		relief = .33;
		seams = .17;
	} else if (finish_type == 4) {
		finish_uv = site / vec2(5.7, 9.1);
		panel_span = vec2(1.8, 10.8);
		base = vec3(.052,.074,.088);
		roughness = .67;
		metal = .13;
		relief = .40;
		seams = .36;
	} else if (finish_type == 5) {
		finish_uv = site / vec2(3.1, 5.6);
		base = vec3(.035,.045,.050);
		roughness = .75;
		metal = .047;
		relief = .26;
		seams = 0.0;
	}
	if (lamp_power > 0.0) {
		finish_uv = site / vec2(1.6,2.7);
		scan_layer = 0.0;
	}
	vec2 panels = site / panel_span;
	vec2 offset = vec2(address * .137, address * .211);
	vec4 surface = texture(cladding,vec3(finish_uv + offset,scan_layer));
	float drift = texture(cladding,vec3(site / vec2(17.0,47.0) + offset.yx,0.0)).r;
	float wash = smoothstep(.37, .70, drift);
	float panel_value = room_noise(floor(panels) + address);
	float distant = smoothstep(.24, .94, max(fwidth(panels.x), fwidth(panels.y)));
	float panel_mix = mix(panel_value, .5, distant);
	float grain = .42 + .64 * surface.r + .42 * drift + .19 * (panel_mix - .5);
	float edge = city_window_coverage(panels.x,.052,.027);
	float course = city_window_coverage(panels.y,.036,.029);
	// Staining follows the joints and dries toward the middle of each panel.
	float runoff = edge * wash * (1.0 - smoothstep(.13,.94,fract(panels.y)));
	base *= grain * (1.0 - seams * (edge + .83 * course + .59 * runoff));
	base *= mix(.82,1.10,drift) * (horizontal ? roof_finish * 0.86 : 0.64);
	base = mix(base, vec3(.0095,.0145,.0210) * grain * mix(.84,1.16,drift), night_shelter * .92);
	base *= finish_tint.rgb;
	vec2 patch_uv = mat2(vec2(.799,.602),vec2(-.602,.799)) * site / vec2(3.4,5.2) + offset.yx;
	vec4 patch = vec4(.5);
	float weathered = 0.0;
	if (maintenance_wear > 0.0) {
		patch = texture(cladding, vec3(patch_uv, scan_layer));
		float patch_edge = smoothstep(.39,.66,patch.r*.58 + drift*.42);
		float water = horizontal ? max(edge,course) * wash : runoff;
		weathered = maintenance_wear * clamp(.64*patch_edge + .72*water,0.0,1.0);
		// Replacement sheets and old bitumen catch the same light differently.
		// Grain breaks into dark deposits below joints and exposed edges.
		float renewal = smoothstep(.66,.89,panel_mix) * (1.0-patch_edge);
		vec3 deposit = finish_type == 2 || finish_type == 4 ? vec3(.88,.77,.66) : vec3(.73,.77,.78);
		base *= mix(vec3(1.0),deposit,weathered) * (1.0 + maintenance_wear*(.27*renewal + .16*(patch.r-.5)));
	}
	// Rain-slicked puddle roughness mask on flat rooftops: preserves ink-black diffuse silhouette
	// while catching crisp broken specular reflections of neon, patrol beams & polluted sky!
	float wet_roof = horizontal ? smoothstep(.40, .72, drift * .62 + surface.r * .38) : 0.0;
	float rain_puddle = horizontal ? smoothstep(.58, .80, drift * .52 + surface.r * .48) : 0.0;
	ROUGHNESS = mix(clamp(roughness + (surface.a - .45)*.22 + runoff*.04, .50,.94), .76, night_shelter);
	ROUGHNESS = mix(ROUGHNESS, mix(.84,.93,patch.a), weathered*.55);
	ROUGHNESS = mix(ROUGHNESS, .22, wet_roof * .70);
	ROUGHNESS = mix(ROUGHNESS, .09, rain_puddle * .82);
	METALLIC = mix(metal,.08,night_shelter);
	SPECULAR = mix(mix(.24,.20,night_shelter), .64, wet_roof * .75);
	SPECULAR = mix(SPECULAR, .88, rain_puddle * .80);
	float glass_fraction = 0.0;
	if (street_frontage && glazing && !horizontal) {
		float pane_area;
		float spandrel;
		EMISSION = occupied_front(site, eye_at_pane, pane_area, spandrel);
		vec3 sill_metal = base * (1. - .29 * spandrel);
		vec3 smoked_glass = mix(vec3(.010,.018,.024) * grain, base * .77, night_shelter);
		ALBEDO = mix(sill_metal, smoked_glass, pane_area);
		ROUGHNESS = mix(ROUGHNESS, .51 + .12 * surface.a, pane_area * (1. - night_shelter));
		glass_fraction = pane_area;
	} else if (glazing && !horizontal) {
		vec2 cell = floor(bay);
		float far_plant = step(0.87, room_noise(vec2(floor((cell.y + address) / 5.0), address * 2.9)));
		float group_size = window_type == 0 ? 3. : 1.;
		float office = room_noise(vec2(floor((bay.x+address)/group_size),cell.y)+address);
		float bank = room_noise(floor((bay+vec2(11.2,address))/vec2(17.,5.))+address);
		float occupancy_mask = smoothstep(occupancy,occupancy+.17,office*.70+bank*.30);
		float sill = city_window_coverage(bay.y,.55,window_type == 1 ? .125 : .092);
		float mullion = city_window_coverage(bay.x,.50,window_type == 1 ? .22 : (window_type == 2 ? .24 : .38));
		float inset = sill * mullion * (1.0 - far_plant * 0.85);
		float blind = city_window_coverage(bay.y,.57,.07);
		float floor_live = smoothstep(.07,.68,room_noise(vec2(cell.y,address*1.9)));
		float room = room_noise(cell+vec2(address,-17.));
		float panes = inset*(.64+.36*blind)*occupancy_mask*(.19+.81*floor_live)*(.24+.76*smoothstep(.13,.77,room));
		float tint = room_noise(vec2(floor(bay.x/13.),cell.y)+address*2.);
		vec3 light = mix(vec3(.36,.68,.82),vec3(.80,.88,.92),smoothstep(.32,.70,tint));
		light = mix(light,vec3(.90,.62,.36),smoothstep(.88,1.,tint)*.88);
		light = mix(light,vec3(.34,.84,.72),step(0.92, room) * 0.55);
		vec3 glass_base = mix(vec3(.013,.029,.037),base,night_shelter);
		ALBEDO = mix(base,glass_base,inset*.74);
		glass_fraction = inset;
		// A few occupied rooms share bright office lighting along the same floor.
		float open_office = smoothstep(.68,.92,bank) * smoothstep(.53,.85,office);
		EMISSION = light*panes*window_power*(.33+.44*bank+1.45*open_office);
	} else {
		ALBEDO = base;
	}
	// Directional upward sky-return + crisp grazing Fresnel edge sheen: keeps camera-facing
	// foreground vertical walls deep dark silhouette while outlining roof lips, pipes & shed seams.
	float up_sky = smoothstep(.12, .96, local_normal.y);
	float edge_fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 4.2);
	EMISSION += night_shelter * (0.08 + 0.92 * up_sky) * grain * mix(.84,1.18,drift) * vec3(.0016,.0028,.0044);
	EMISSION += (1.0 - glass_fraction * 0.7) * edge_fresnel * (0.18 + 0.82 * up_sky) * vec3(.0024,.0042,.0064);
	EMISSION += rain_puddle * vec3(0.0024, 0.0046, 0.0068) * (1.0 - night_shelter * 0.45);
	relief *= mix(1.0,.60,night_shelter) * mix(1.0,.21,glass_fraction);
	if (lamp_power > 0.0) {
		float flutes = city_window_coverage(site.x/.14,.5,.16);
		float frost = .80 + .15 * surface.r + .09 * flutes;
		ALBEDO = lamp_colour.rgb * (.37 * frost);
		EMISSION = lamp_colour.rgb * lamp_power * frost;
		if (occupied_gallery) {
			// Each pane has its own room slice and physical mullions. Adjacent panes
			// share the same colour of light without reading as a solid diffuser.
			float room = floor(room_noise(vec2(floor(UV.x), address)) * 23.99);
			vec2 pane_uv = vec2(fract(UV.x), UV.y);
			vec3 room_light = textureGrad(room_faces, vec3(pane_uv, room), dFdx(UV), dFdy(UV)).rgb;
			float lit = dot(room_light, vec3(.213, .715, .072));
			float ceiling = 1.0 - smoothstep(.018, .10, abs(pane_uv.y - .16));
			EMISSION *= .10 + .78 * sqrt(lit) + .21 * ceiling;
			ALBEDO *= .17;
		}
		ROUGHNESS = .57 + .19 * surface.a;
		METALLIC = 0.0;
		SPECULAR = .22;
		relief = .14;
	}
	vec3 geometric = normalize(NORMAL);
	vec2 ripple = vec2(0.0);
	if (rain_puddle > 0.05) {
		float r1 = sin(site.x * 5.2 + site.y * 3.8 + TIME * 4.6) * cos(site.y * 6.4 - TIME * 3.9);
		float r2 = cos(site.x * 8.1 - site.y * 5.7 - TIME * 5.4);
		ripple = vec2(r1, r2) * (0.09 * rain_puddle);
	}
	vec3 fine = relief_normal(geometric, VERTEX, finish_uv, (surface.gb*2.-1.)*relief + ripple);
	if (maintenance_wear > 0.0) {
		vec3 patched = relief_normal(geometric, VERTEX, patch_uv, (patch.gb*2.-1.)*.5);
		fine = normalize(mix(fine,patched,maintenance_wear*(.22 + .37*weathered)*(1.0-glass_fraction)));
	}
	if (lamp_power <= 0.0 && seams > 0.0) {
		float shoulder = scan_layer < .5 ? .165 : .118;
		float seam_height = -.13 * seams * recessed_seam(panels, panel_span, shoulder);
		vec3 shaped = surface_relief_normal(fine, VERTEX, seam_height);
		fine = normalize(mix(fine, shaped, (1.0 - glass_fraction) * (1.0 - rain_puddle * .55)));
	}
	NORMAL = fine;
}
