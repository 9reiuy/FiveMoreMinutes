shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, fog_disabled, depth_draw_always;
#include "res://shaders/preview/red_sea_swell.gdshaderinc"
#include "res://shaders/preview/red_sea_swash.gdshaderinc"

uniform sampler2D opaque_harbor : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D tide_bed : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D shoal_sand : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D shoal_normal : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D reflected_harbor : source_color, filter_linear, repeat_disable;
uniform sampler2D wave_sky : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray swash_density : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool planar_reflection = false;
uniform float seconds = 0.0;
uniform float clear_sky : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D contact_distance : hint_default_white, filter_linear, repeat_disable;
uniform bool enable_contact_foam = true;
// Consecutive XZ points are physical contact edges. Repeat the first point
// to close a hull; an open breakwater must end at its final surveyed corner.
uniform vec2 shore_points[32];
uniform vec2 wreck_points[12];
uniform int shore_count = 0;
uniform int wreck_count = 0;
varying vec3 sea_position;

float cell_hash(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float water_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell_hash(i), cell_hash(i + vec2(1, 0)), w.x),
		mix(cell_hash(i + vec2(0, 1)), cell_hash(i + vec2(1)), w.x), w.y);
}

// Density is a looped, advected fluid field. Rotate and stretch along the
// moving crest so its entrained bubbles tear across the crest as it breaks.
float crest_cells(vec2 p,float frame) {
	float a = mod(floor(frame),32.0);
	return mix(texture(swash_density,vec3(p,a)).r,
		texture(swash_density,vec3(p,mod(a+1.0,32.0))).r,fract(frame));
}

// Value and analytic derivatives of a smooth stochastic height field. Rotated,
// non-square cells give short, crossing wave faces without a shared wavefront.
vec3 wave_patch(vec2 p, vec2 along, vec2 frequency, vec2 drift) {
	vec2 across = vec2(-along.y, along.x);
	vec2 q = vec2(dot(p, along), dot(p, across)) * frequency + drift;
	vec2 i = floor(q), f = fract(q);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = cell_hash(i), b = cell_hash(i + vec2(1, 0));
	float c = cell_hash(i + vec2(0, 1)), d = cell_hash(i + vec2(1));
	float cross_term = a - b - c + d;
	float level = a + (b - a) * u.x + (c - a) * u.y + cross_term * u.x * u.y;
	vec2 gradient = along * (b - a + cross_term * u.y) * du.x * frequency.x
		+ across * (c - a + cross_term * u.x) * du.y * frequency.y;
	float footprint = max(length(dFdx(q)), length(dFdy(q)));
	float resolved = 1.0 - smoothstep(.34, 1.52, footprint);
	return vec3(mix(.5, level, resolved), gradient * resolved);
}

// Wind ripples change the scattering normal independently of the longer
// swell. Their phase footprint filters out frequencies narrower than a pixel.
vec2 wind_ripple(vec2 p, vec2 d, float k, float offset) {
	vec2 side = vec2(-d.y,d.x);
	vec2 fetch_uv = vec2(dot(p,d)*.36,dot(p,side)*.60);
	float drift = seconds*.15;
	float patch = water_noise(fetch_uv + vec2(-drift,offset));
	float skew = water_noise(fetch_uv*1.68 + vec2(offset*.43,-drift));
	float phase = k*dot(p,d) + offset-seconds*sqrt(9.81*k)
		+ 3.3*patch + 1.9*skew + .8*sin(.19*k*dot(p,side)+.61*offset);
	float visibility = 1.0-smoothstep(.72,2.85,fwidth(phase));
	return visibility*(d + side*(skew-.50)*.44)*(cos(phase)+.13*cos(2.0*phase))*(.46+.70*patch);
}

float segment_distance_sq(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b-a;
	vec2 d = p-a-ab*clamp(dot(p-a, ab)/max(dot(ab,ab),.0001),0.0,1.0);
	return dot(d,d);
}

// Distance to the actual static shoreline. The gradient points from the
// solid into open water, so windward faces and sheltered backs foam differently.
vec3 bed_contact(vec2 p) {
	vec2 origin = vec2(-94.0,-173.0), extent = vec2(164.0,182.0);
	vec2 uv = (p-origin)/extent;
	vec2 margin = min(p-origin,origin+extent-p);
	if (min(margin.x,margin.y) > .5 && textureSize(contact_distance,0).x > 2) {
		float d = texture(contact_distance,uv).r*3.5;
		vec2 dx = vec2(.24,0.0)/extent, dz = vec2(0.0,.24)/extent;
		float x = texture(contact_distance,uv+dx).r-texture(contact_distance,uv-dx).r;
		float z = texture(contact_distance,uv+dz).r-texture(contact_distance,uv-dz).r;
		vec2 derivative = vec2(x,z);
		return vec3(d, derivative/max(length(derivative),.016));
	}
	float squared = 1e8;
	for (int i=1;i<min(shore_count,32);i++) {
		squared = min(squared,segment_distance_sq(p,shore_points[i-1],shore_points[i]));
	}
	for (int i=1;i<min(wreck_count,12);i++) {
		squared = min(squared,segment_distance_sq(p,wreck_points[i-1],wreck_points[i]));
	}
	return vec3(min(sqrt(squared),3.5),-.8,0.0);
}

varying vec3 large_wave;
varying float peak_compression;
varying float cross_shore;
varying float spilling;

// The surveyed waterline runs north. Search the two adjacent stations once
// per water vertex, interpolating the same east/west offset as the beach.
vec2 shore_section(vec2 p) {
	if (shore_count < 2) {return vec2(-200.0,0.0);}
	int a = 0, b = shore_count-1;
	for (int i=0;i<5;i++) {
		int mid = (a+b)/2;
		if (shore_points[mid].y >= p.y) {a=mid;} else {b=mid;}
	}
	b = min(a+1,shore_count-1);
	vec2 edge = shore_points[b]-shore_points[a];
	float fraction = clamp((p.y-shore_points[a].y)/min(-.001,edge.y),0.0,1.0);
	return vec2(p.x-mix(shore_points[a].x,shore_points[b].x,fraction),edge.x/min(-.001,edge.y));
}

void vertex() {
	vec2 p = VERTEX.xz;
	float lod = 1.0-smoothstep(112.0,285.0,length(CAMERA_POSITION_WORLD.xz-p));
	vec3 disp;
	vec2 slope;
	float compression;
	ocean_frame(p,seconds,disp,slope,compression);
	vec2 section = shore_section(p);
	cross_shore = section.x;
	float shelf_fraction = clamp((cross_shore + 17.0) / 12.2, 0.0, 1.0);
	float shallow = shelf_fraction * shelf_fraction * (3.0 - 2.0 * shelf_fraction);
	vec2 shore_gradient = vec2(1.0, -section.y);
	vec2 shelf_gradient = shore_gradient * (6.0 * shelf_fraction * (1.0 - shelf_fraction) / 12.2);

	// The breaker still travels towards land. In ankle-deep water the
	// following trough leaves a thin sheet instead of cutting a deep channel.
	float cycle = swash_phase(p.y,seconds)-.084*cross_shore-.055;
	float crest = 6.2831853*cycle;
	float co = cos(crest), si = sin(crest);
	float set_angle = p.y*.22+floor(cycle)*1.67;
	float set_energy = mix(cos(set_angle),cos(set_angle+1.67),smoothstep(.28,.72,fract(cycle)));
	float shoal = .255+.235*smoothstep(.06,.85,.5+.5*set_energy);
	float height = shoal*(co+.29*cos(2.0*crest)-.09);
	float derivative = -shoal*(si+.58*sin(2.0*crest))*6.2831853;
	vec2 shoal_gradient = vec2(-.084,.009+.015295*cos(.161*p.y)+.01911*cos(.39*p.y+.46)+.084*section.y);
	float thin = clamp((cross_shore + 8.6) / 6.45, 0.0, 1.0);
	float settling = thin * thin * (3.0 - 2.0 * thin);
	vec2 settling_gradient = shore_gradient * (6.0 * thin * (1.0 - thin) / 6.45);
	float drawdown = min(height,0.0);
	float resistance = 1.0 - drawdown / .09;
	float resisted = drawdown / resistance;
	float recovered = resisted - drawdown;
	float moving_sheet = height + settling * recovered;
	vec2 sheet_slope = derivative * shoal_gradient * mix(1.0,1.0 / (resistance * resistance),settling)
		+ recovered * settling_gradient;

	float toe_fraction = clamp((cross_shore + 5.2) / 5.0, 0.0, 1.0);
	float toe_fade = 1.0 - .94 * toe_fraction * toe_fraction * (3.0 - 2.0 * toe_fraction);
	vec2 toe_gradient = -.94 * shore_gradient * (6.0 * toe_fraction * (1.0 - toe_fraction) / 5.0);
	float toe_height = moving_sheet * toe_fade + .034 * settling;
	vec2 toe_slope = sheet_slope * toe_fade + moving_sheet * toe_gradient + .034 * settling_gradient;
	slope = mix(slope, toe_slope, shallow) + (toe_height - disp.y) * shelf_gradient;
	disp.y = mix(disp.y, toe_height, shallow);
	disp.xz *= 1.0-shallow;
	// The forward face steepens before the crest reaches the toe.
	float leading_face = smoothstep(.05,.64,-si)*smoothstep(-.08,.64,co);
	float outer_break = smoothstep(-1.0,.35,co)*smoothstep(-.77,.08,si);
	float shore_break = mix(outer_break,leading_face,smoothstep(-10.0,-5.0,cross_shore));
	spilling = shallow*shore_break*(1.0-smoothstep(-2.4,.0,cross_shore));
	large_wave = vec3(disp.y,slope)*lod;
	peak_compression = compression*lod;
	VERTEX += disp*lod;
	sea_position = VERTEX;
}

// Bed heights and rock coverage from the actual shore meshes. A refracted
// ray can reach the sand below the camera framing, especially at low tide.
vec2 surveyed_bed(vec2 xz) {
	vec2 uv = (xz - vec2(-22.0, -154.0)) / vec2(62.0, 148.0);
	vec2 margin = min(uv, 1.0 - uv);
	float in_survey = smoothstep(0.0, .018, min(margin.x, margin.y));
	vec2 data = textureLod(tide_bed, uv, 0.0).rg * in_survey;
	return vec2(data.r * 5.0 - 4.0, data.g);
}

vec3 bottom_radiance(vec3 bed, float rock, float water_height,
		mat4 view, mat4 projection, mat4 inverse_projection, mat4 inverse_view) {
	vec2 texel = bed.xz / 15.0 + vec2(.26, .41);
	vec3 stone = texture(shoal_sand, texel).rgb;
	vec2 relief = texture(shoal_normal, texel).rg * 2.0 - 1.0;
	float grains = dot(stone, vec3(.30, .59, .11));
	float grain_light = clamp(1.0 + dot(relief, vec2(-.24, .32)), .72, 1.26);
	vec3 seen_through_water = mix(vec3(.073, .038, .027), vec3(.252, .158, .115), grains);
	seen_through_water *= grain_light * mix(1.0, .49, rock);

	// On screen, borrow actual lighting and finer shape detail from the
	// opaque shore. Never pick up sky or a dry rock in front of the bed.
	vec3 point_view = (view * vec4(bed, 1.0)).xyz;
	vec4 clip = projection * vec4(point_view, 1.0);
	if (clip.w > 0.0) {
		vec2 uv = clip.xy / clip.w * .5 + .5;
		vec2 margin = min(uv, 1.0 - uv);
		float inset = min(margin.x, margin.y);
		if (inset > .002) {
			float depth = textureLod(opaque_depth, uv, 0.0).r;
			vec4 scene = inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
			vec3 real_point = scene.xyz / scene.w;
			float surface_y = (inverse_view * vec4(real_point, 1.0)).y;
			float submerged = 1.0 - smoothstep(water_height - .043, water_height + .005, surface_y);
			float similar_depth = 1.0 - smoothstep(.20, 1.35, abs(real_point.z - point_view.z));
			float visible = smoothstep(.002, .022, inset) * step(.000001, depth) * submerged * similar_depth;
			vec3 actual = textureLod(opaque_harbor, uv, 0.0).rgb;
			vec3 lighting = seen_through_water * .73 + actual * vec3(1.10, .82, .60);
			seen_through_water = mix(seen_through_water, lighting, visible);
		}
	}
	return seen_through_water;
}


void fragment() {
	vec2 p = sea_position.xz;
	vec3 ray = normalize(sea_position-CAMERA_POSITION_WORLD);
	float distance_m = length(sea_position-CAMERA_POSITION_WORLD);
	float fetch = water_noise(p*.095+vec2(seconds*-.026,2.8));
	vec2 displaced = p + large_wave.yz*.39 + fetch*vec2(1.6,-.9);
	vec3 chop = wave_patch(displaced, vec2(.773,.635), vec2(.56,1.53), vec2(.22,-.48)*seconds);
	vec3 rebound = wave_patch(displaced+.33*chop.yz, vec2(-.891,.454), vec2(.92,2.14), vec2(-.43,-.58)*seconds+11.31);
	vec3 capillary = wave_patch(displaced+.11*rebound.yz, vec2(.514,-.858),vec2(2.91,5.72),vec2(.73,-1.12)*seconds+3.47);
	float wind = mix(.29,1.05,fetch);
	vec2 capillary_slope = .037*wind_ripple(displaced+.13*chop.yz,vec2(.605,.796),9.2,1.8)
		+.020*wind_ripple(displaced+.11*rebound.yz,vec2(.146,.989),20.7,4.0);
	// Keep the long-wave slope from the displaced mesh. A smaller wind
	// surface rides on it and loses its finest facets with distance.
	float resolved_wind = 1.0 - smoothstep(24.0, 132.0, distance_m);
	vec2 broad_slope = large_wave.yz + wind * (.038 * chop.yz + .022 * rebound.yz);
	vec2 fine_slope = wind * (.014 * capillary.yz + 1.04 * capillary_slope) * resolved_wind;
	vec2 slope = broad_slope + fine_slope;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 crest_normal = normalize(vec3(-broad_slope.x, 1.0, -broad_slope.y));

	float shelf_path = 8.0;
	vec3 deep_water = vec3(.023, .00085, .0021);
	vec3 basin = deep_water;
	if (cross_shore > -9.0 && distance_m < 165.0) {
		vec3 refracted = refract(ray, normal, .7502);
		vec2 floor_xz = p;
		vec2 bed = surveyed_bed(floor_xz);
		float downward = max(.52, -refracted.y);
		// Intersect the bent ray with the surveyed shelf. The search stays
		// within the continuous, gently sloping surface near the shore.
		for (int i = 0; i < 3; i++) {
			float travel = clamp((sea_position.y - bed.x) / downward, 0.0, 4.2);
			floor_xz = p + refracted.xz * travel;
			bed = surveyed_bed(floor_xz);
		}
		float column = max(0.0, sea_position.y - bed.x);
		shelf_path = column / downward;
		float bottom_visibility = (1.0 - smoothstep(1.23, 1.85, column))
			* smoothstep(-7.0, -4.4, shore_section(floor_xz).x)
			* (1.0 - smoothstep(112.0, 165.0, distance_m));
		if (bottom_visibility > .001) {
			vec3 floor_position = vec3(floor_xz.x, bed.x, floor_xz.y);
			vec3 bottom = bottom_radiance(floor_position, bed.y, sea_position.y,
				VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
			vec3 transmission = exp(-vec3(.47, 1.18, 1.51) * shelf_path);
			basin += (bottom - deep_water) * transmission * bottom_visibility;
		}
	}

	// The extended overcast horizon is brighter than the underside of the
	// storm bank. Use the real wave angle to distinguish facing slopes.
	vec3 crest_ray = reflect(ray, crest_normal);
	vec3 reflection_ray = reflect(ray, normal);
	float weather_detail = 1.0 - smoothstep(35.0, 130.0, distance_m);
	float sky_visible = smoothstep(-.095, .046, crest_ray.y);
	vec2 sky_uv = vec2(.563 + atan(crest_ray.x, -crest_ray.z) * .265,
		clamp(.465 - asin(clamp(crest_ray.y, -1.0, 1.0)) * .72, .02, .49));
	float cloud_gap = mix(.48, 1.0, smoothstep(.13, .52, textureLod(wave_sky, sky_uv, 2.8).g));
	float horizon_center = .115 + .028 * smoothstep(-.23, .32, crest_ray.x);
	float horizon_width = mix(.118, .21, 1.0 - weather_detail);
	float facet_elevation = mix(crest_ray.y, reflection_ray.y, .58 * weather_detail);
	float horizon_distance = (facet_elevation - horizon_center) / horizon_width;
	float reflected_bank = exp(-horizon_distance * horizon_distance) * cloud_gap;
	vec3 sky_reflection = mix(vec3(.006, .009, .016), vec3(.052, .072, .104), reflected_bank);
	vec3 adjacent_wave = deep_water * vec3(.48, .32, .40);

	// Turbulence spreads the reflection across the breaking shore.
	float shore_mix = smoothstep(-8.4, -.85, cross_shore);
	float shore_roughness = shore_mix * mix(.79, 1.0, spilling);
	vec3 city = sky_reflection;
	if (planar_reflection) {
		vec2 projection_slope = broad_slope * mix(.38, .24, shore_roughness) + fine_slope * .83;
		vec3 projection_normal = normalize(vec3(-projection_slope.x, 1.0, -projection_slope.y));
		vec3 projected_reflection = reflect(ray, projection_normal);
		vec3 mirror_ray = vec3(projected_reflection.x, -projected_reflection.y, projected_reflection.z);
		vec3 warped_view = mat3(VIEW_MATRIX) * mirror_ray;
		vec3 level_view = mat3(VIEW_MATRIX) * ray;
		vec2 shift = warped_view.xy / max(.12, -warped_view.z) - level_view.xy / max(.12, -level_view.z);
		shift *= .27 * abs(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
		vec2 distortion_limit = vec2(.031, .066);
		shift = distortion_limit * shift / (distortion_limit + abs(shift));
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + shift;
		vec2 margin = min(uv, 1.0 - uv);
		float sample_weight = smoothstep(.004, .050, min(margin.x, margin.y));
		// The unresolved short waves broaden the reflection more in
		// elevation than sideways, especially towards the horizon.
		vec2 scatter = vec2(.0018 + .0015 * wind, .0032 + .0065 * (1.0 - weather_detail))
			+ shore_roughness * vec2(.007, .016);
		vec3 sample_color = .54 * texture(reflected_harbor, uv).rgb;
		sample_color += .115 * (texture(reflected_harbor, uv + vec2(scatter.x, 0)).rgb
			+ texture(reflected_harbor, uv - vec2(scatter.x, 0)).rgb);
		sample_color += .115 * (texture(reflected_harbor, uv + vec2(0, scatter.y)).rgb
			+ texture(reflected_harbor, uv - vec2(0, scatter.y)).rgb);
		float luma = dot(sample_color, vec3(.2126, .7152, .0722));
		float reflected_structure = smoothstep(.008, .058, luma);
		vec3 tinted_sample = sample_color * vec3(1.06, 0.88, 0.90);
		city = mix(sky_reflection * .78 + tinted_sample * .22, tinted_sample,
			reflected_structure * sample_weight * (1.0 - .78 * shore_roughness));
	}
	vec3 reflected = mix(adjacent_wave, city, sky_visible);
	float fresnel = .024 + .976 * pow(1.0 - clamp(dot(-ray, normal), .02, 1.0), 4.6);
	vec3 colour = mix(basin, reflected, .045 + .84 * fresnel);
	// A second, sharper light response follows the resolved wind facets.
	float widened_aperture = .052 + min(.045, fwidth(reflection_ray.y) * .74);
	float aperture = (reflection_ray.y - horizon_center - .022) / widened_aperture;
	float flakes = smoothstep(.016, .072, dot(fine_slope, vec2(.48, .877)) + .034 * (capillary.x - .5));
	float gleam = sky_visible * exp(-aperture * aperture) * cloud_gap * flakes
		* weather_detail * .076 / widened_aperture;
	colour += vec3(.042, .068, .102) * gleam;

	float haze = 1.0 - exp(-distance_m / 145.0);
	float distant = smoothstep(.22, .88, haze);
	float distance_air = smoothstep(.78, 1.0, distant);
	colour = mix(colour, vec3(.008, .00085, .0024), .77 * distant);
	colour = mix(colour, vec3(.0045, .0092, .017), .30 * distance_air);

	float lifted = smoothstep(.035, .30, large_wave.x);
	float overturned = smoothstep(.094, .26, peak_compression) * lifted;
	float facets = .44 * chop.x + .37 * rebound.x + .19 * capillary.x;
	float scars = smoothstep(.46, .73, facets) * smoothstep(.28, .69, fetch + chop.x * .19);


	if (spilling>.025 || overturned>.10) {
		// Seaward of the toe the broken lip falls down the front and blows
		// holes in the trailing foam. The foam travels with the roller.
		float shelf = smoothstep(-20.0,-6.0,cross_shore);
		vec2 direction = normalize(mix(vec2(.79,.613),vec2(1.0,.04),shelf));
		vec2 rolling = p - seconds*mix(3.8,1.57,shelf)*direction;
		vec2 along_crest = vec2(dot(rolling,vec2(-direction.y,direction.x)),dot(rolling,direction));
		float tear = water_noise(along_crest*vec2(.31,.47));
		vec2 uv = along_crest*vec2(.13,.19) + vec2(.12,-.16)*tear;
		float frame = seconds*4.2+tear*2.4;
		float cells = crest_cells(uv,frame);
		float bubbles = crest_cells(uv*2.72+.39,frame+14.0);
		float density = .46*cells+.36*bubbles+.18*rebound.x;
		float islands = smoothstep(.25,.64,tear+.31*(chop.x-.5));
		float lip = smoothstep(.50,.84,spilling+.43*(tear-.5)+.17*(density-.5));
		float bubble_mass = smoothstep(.19,.72,density);
		float froth = lip*islands*bubble_mass*(.52+.48*density);
		float whitecaps = .24*overturned*scars*smoothstep(.22,.64,density);
		colour = mix(colour,vec3(.22,.215,.225),max(froth,whitecaps)*(1.0-distant));
	}

	if (enable_contact_foam) {
		vec3 contact = bed_contact(p);
		if (contact.x<2.7) {
			float incoming = clamp(dot(-vec2(.845,.535),contact.yz),0.0,1.0);
			float shore_wind = .25+.75*incoming;
			float shore = smoothstep(-4.6,-2.5,cross_shore);
			float sea_lift = smoothstep(-.063,.175,large_wave.x+.052*(chop.x-.5));
			float runup = shore_wind*sea_lift;
			float wash = water_noise(p*vec2(.92,.49)+vec2(-seconds*.11,seconds*.05));
			float coarse = water_noise(p*vec2(.43,.71)+vec2(1.8,seconds*-.061));
			// Offshore rocks still catch wave-driven spray at their own edge.
			float span = .20 + 1.52*runup;
			float inside = 1.0-smoothstep(.08,span+.08,contact.x);
			vec2 sheet = p*vec2(1.6,2.1)+vec2(-seconds*.18,seconds*.12)+contact.yz*.49*sea_lift;
			float cells = water_noise(sheet)+.24*water_noise(sheet*2.22-2.31);
			float holes = smoothstep(.23,.49,cells)*smoothstep(.28,.65,coarse+.22*wash);
			float breaking = smoothstep(.11,.62,runup+.33*wash-.13);
			float lip_dist = abs(contact.x-span*(.61+.45*wash));
			float lip = (1.0-smoothstep(.022,.11+min(.2,fwidth(contact.x)),lip_dist)) * holes * breaking;
			float froth = inside*holes*(.14+.79*breaking)*(.37+.63*wash);
			float gaps = smoothstep(.25,.70,water_noise(sheet*1.43+contact.yz*2.1));
			float rock_foam = min(.49, (froth + .30*lip)*(.19+.81*gaps));

			float cycle = swash_phase(p.y,seconds);
			float phase = fract(cycle);
			float run = swash_reach(p.y,floor(cycle),phase) - cross_shore;
			float approach = swash_incoming(phase);
			float foam_lip = 1.0-smoothstep(.11,.47,abs(run-.09));
			float wake = smoothstep(.04,.43,run)*(1.0-smoothstep(.74,1.9,run));
			vec2 settled_uv = p*vec2(1.76,1.43);
			float settled = smoothstep(.41,.74,water_noise(settled_uv)+.12*coarse);
			float toe = 1.0-smoothstep(.20,1.15,contact.x);
			// Only the arriving crest carries a mobile rim. Retreat thins
			// small, anchored islands without sweeping a ribbon up the shore.
			float shore_foam = approach*(.39*foam_lip+.16*wake)*holes*shore_wind
				+ swash_residue(phase)*.14*settled*toe;
			float foam = mix(rock_foam,shore_foam,shore);
			colour = mix(colour,vec3(.165,.158,.168),foam*(1.0-.82*distant));
		}
		// Organic breaking-surf foam collar swirling around the submerged concrete tetrapods along the seawall toe
		if (p.y < -90.0 && p.y > -565.0 && p.x > -105.0 && p.x < 30.0) {
			float d2 = segment_distance_sq(p, vec2(21.2, -96.0), vec2(17.5, -128.0));
			d2 = min(d2, segment_distance_sq(p, vec2(17.5, -128.0), vec2(-10.5, -176.0)));
			d2 = min(d2, segment_distance_sq(p, vec2(-24.0, -262.0), vec2(-83.0, -414.0)));
			d2 = min(d2, segment_distance_sq(p, vec2(-83.0, -414.0), vec2(-85.0, -558.0)));
			float td = sqrt(d2);
			if (td < 9.5) {
				float swell_pulse = smoothstep(-0.12, 0.24, large_wave.x + 0.08 * sin(p.y * 0.14 - seconds * 1.4));
				float n_a = water_noise(p * vec2(0.52, 0.44) + vec2(-seconds * 0.14, seconds * 0.08));
				float n_b = water_noise(p * vec2(1.38, 1.16) + vec2(seconds * 0.11, -seconds * 0.16) + 4.3);
				float band_w = 2.4 + 4.6 * n_a + 1.8 * swell_pulse;
				float ring = (1.0 - smoothstep(0.6, band_w, td)) * smoothstep(0.24, 0.72, n_a * 0.55 + n_b * 0.45);
				float lacy = smoothstep(0.32, 0.78, n_b + 0.22 * swell_pulse);
				float tetra_foam = clamp(ring * (0.34 + 0.66 * lacy) * (0.48 + 0.52 * swell_pulse), 0.0, 0.68);
				float dist_fade = 1.0 - smoothstep(95.0, 440.0, distance_m) * 0.68;
				// Subtle pale-rose coastal sea-foam tinted gently by the crimson tide
				vec3 foam_col = mix(vec3(0.14, 0.068, 0.078), vec3(0.22, 0.195, 0.205), lacy);
				colour = mix(colour, foam_col, tetra_foam * dist_fade * 0.78);
			}
		}
	}
	ALBEDO = colour*mix(.72,1.0,clear_sky);
}
