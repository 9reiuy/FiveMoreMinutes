shader_type fog;

uniform sampler2D channel_profile : filter_linear, repeat_enable;
uniform sampler2D district_light : filter_linear, repeat_enable;
uniform float circuit_length = 1008.0;
uniform vec3 scattering : source_color = vec3(.66, .77, .87);
uniform vec3 upper_airlight : source_color = vec3(.38, .47, .59);
uniform vec3 lower_airlight : source_color = vec3(.44, .57, .71);
uniform vec3 street_airlight : source_color = vec3(.53, .62, .72);
uniform vec3 well_airlight : source_color = vec3(.645, .75, .85);
uniform vec3 skylight_color : source_color = vec3(.65, .671, .75);
uniform vec3 crossing_airlight : source_color = vec3(.675, .715, .78);
uniform vec3 arcade_airlight : source_color = vec3(.82, .72, .64);

void fog() {
	// The profile records the flight axis, market axis and both market bank setbacks.
	float u = fract(-WORLD_POSITION.z / circuit_length);
	float column = u + .5 / float(textureSize(channel_profile, 0).x);
	vec4 channel = texture(channel_profile, vec2(column, 1.0 / 6.0));
	vec2 retaining_recess = texture(channel_profile, vec2(column, 5.0 / 6.0)).rg;
	float y = WORLD_POSITION.y;
	float setback = channel.b + channel.a;
	float opening = smoothstep(1.6, 12.3, setback);
	float shoulder = clamp((-30.93 - y) / 4.83, 0.0, 1.0) * clamp((y + 132.0) / 80.15, 0.0, 1.0);
	float extra_width = (retaining_recess.x + retaining_recess.y) * shoulder;
	float market_axis = channel.g + .5 * (channel.a - channel.b + (retaining_recess.y - retaining_recess.x) * shoulder);
	float above_market = smoothstep(-36.0, -18.0, y);
	float axis = mix(market_axis, channel.r, above_market);
	float width = mix(13.5 + (setback + extra_width) * .50, 21.7 + opening * 2.75, above_market);
	float side = 1.0 - smoothstep(mix(3.2, 5.5, above_market), width, abs(WORLD_POSITION.x - axis));
	float ceiling = mix(-8.7, -4.1, opening);
	float upper = 1.0 - smoothstep(ceiling - 28.0, ceiling, y);
	float lower = smoothstep(-97.0, -58.0, y);
	float ends = smoothstep(.018, .135, min(UVW.x, 1.0 - UVW.x));
	// Clearer air beside the retaining walls keeps the service tier in front of the deeper haze.
	float shaft_rim = smoothstep(.22, .82, abs(WORLD_POSITION.x - market_axis) / (4.85 + (setback + extra_width) * .5));
	float service_tier = smoothstep(-63.0, -48.0, y) * (1.0 - smoothstep(-31.0, -23.0, y));
	float clear_air = shaft_rim * service_tier;
	vec4 district = texture(district_light, vec2(u, .25));
	float air_layer = smoothstep(-78.0, -56.0, y) * (1.0 - smoothstep(-23.0, -7.0, y));
	float ahead = OBJECT_POSITION.z - WORLD_POSITION.z + 61.0;
	// Keep the nearby market and steelwork legible while the far canyon gathers haze.
	float settled_air = mix(.46, .80, smoothstep(49.0, 151.0, ahead));
	float density = mix(.024, .034, opening) * side * upper * lower * ends;
	vec3 airlight = mix(upper_airlight, lower_airlight, 1.0 - smoothstep(-48.0, -14.0, y));
	density *= (1.0 - .55 * clear_air) * mix(1.0, district.a, air_layer) * settled_air;
	// Let air gather at street height down the canyon and leave the near driving lane clear.
	float far_street = smoothstep(16.0, 52.0, ahead) * ends;
	float street_height = smoothstep(-26.0, -8.0, y) * (1.0 - smoothstep(1.9, 15.6, y));
	float between_banks = 1.0 - smoothstep(9.8, 25.5, abs(WORLD_POSITION.x - channel.r));
	float street_density = .00205 * far_street * street_height * between_banks;
	// Span cover, exposure, height and lateral offset are baked in the second row.
	// Thin air above the streets scatters the local lights. Openings behind the bridges hold more haze.
	vec4 span = texture(channel_profile, vec2(column, .5));
	float depth = smoothstep(27.0, 76.0, ahead) * ends;
	float loft = smoothstep(-17.0, -3.0, y) * (1.0 - smoothstep(10.0, 39.0, y));
	float shelter = 1.0 - span.r * mix(.29, .79, smoothstep(0.0, 22.0, y));
	float suspended = between_banks * loft * shelter * .00114;
	float pocket_y = y - span.b;
	float pocket_band = smoothstep(-14.0, -5.0, pocket_y) * (1.0 - smoothstep(4.1, 18.0, pocket_y));
	float pocket_width = 1.0 - smoothstep(3.50, 21.0, abs(WORLD_POSITION.x - channel.r - span.a));
	float open_air = span.g * pocket_band * pocket_width;
	float upper_density = depth * (suspended + open_air * .0034) * mix(.83, 1.11, district.a);
	// Behind the steelwork, the open spans catch a column of light from the occupied levels.
	// The foreground remains sheltered by the same bridge profile.
	float far = smoothstep(61.0, 127.0, ahead) * (1.0 - smoothstep(180.0, 244.0, ahead));
	float flight_x = abs(WORLD_POSITION.x - channel.r);
	float slit = 1.0 - smoothstep(6.2, 19.7, abs(WORLD_POSITION.x - channel.r - span.a * .66));
	float height = y - span.b * .73;
	float rise = smoothstep(-22.0, -9.0, height) * (1.0 - smoothstep(7.2, 38.7, height));
	float crown = smoothstep(18.0, 29.0, y) * (1.0 - smoothstep(44.0, 63.0, y));
	float open_above = smoothstep(78.0, 152.0, ahead) * (1.0 - smoothstep(195.0, 248.0, ahead));
	float exposed = span.g * (.23 + .77 * shelter);
	float crossing_density = exposed * (.0096 * far * rise + .0032 * open_above * crown) * slit * ends;
	float arcade = (smoothstep(11.0, 15.8, flight_x) - smoothstep(22.7, 32.0, flight_x))
		* smoothstep(-28.0, -18.5, y) * (1.0 - smoothstep(-5.3, 8.0, y));
	float arcade_density = .0035 * arcade * exposed * far_street;
	DENSITY = density + street_density + upper_density + crossing_density + arcade_density;
	float total = max(DENSITY, .0001);
	float street_weight = street_density / total;
	ALBEDO = scattering * (1.0 - .78 * street_weight - (.22 * upper_density + .52 * crossing_density) / total);
	vec3 shaft_air = mix(airlight, district.rgb, air_layer * .67) * (1.0 - .22 * clear_air);
	// The recessed shaft catches light deeper downstream, between the retaining walls.
	float core = 1.0 - smoothstep(3.3, 8.3 + setback * .38 + extra_width * .42, abs(WORLD_POSITION.x - market_axis));
	float recess = smoothstep(-98.0, -56.0, y) * (1.0 - smoothstep(-34.0, -25.0, y));
	float downstream = smoothstep(31.0, 69.0, ahead) * (1.0 - smoothstep(142.0, 183.0, ahead));
	float open_well = max(opening, smoothstep(2.4, 9.2, extra_width));
	float backlight = core * recess * downstream * smoothstep(.19, .86, open_well);
	shaft_air = mix(shaft_air, well_airlight * 1.74, backlight * .88);
	// Light from the openings can travel down the canyon. Bridges and the banks shield the nearer shopfronts.
	float skylight = smoothstep(55.0, 144.0, ahead) * shelter;
	vec3 open_sky = skylight_color * 1.33;
	vec3 street_light = mix(street_airlight, open_sky, skylight * (.32 + .68 * span.g));
	EMISSION = (shaft_air * density + street_light * street_density
		+ open_sky * skylight * (.32 + .68 * open_air) * upper_density
		+ mix(crossing_airlight, well_airlight, 1.0 - smoothstep(-19.0, -1.0, y)) * crossing_density
		+ arcade_airlight * arcade_density) / total;
}
