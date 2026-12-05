shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://art/h06_lift_exterior/window_coverage.gdshaderinc"

uniform sampler2DArray cladding : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D harbor_reflection : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float reflection_strength = 0.0;
uniform float floor_pitch = 3.2;
uniform float occupancy = .4;
uniform float address = 17.;
uniform float window_power = 1.;
uniform int window_type = 2;
uniform bool night_watch = false;
varying vec2 eye_slope;

float suite_hash(vec2 id) {
	vec3 p = fract(id.xyx * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void vertex() {
	vec3 eye = (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX,1.)).xyz) * mat3(MODEL_MATRIX);
	eye_slope = vec2(dot(eye,TANGENT), eye.y) / max(.01,dot(eye,NORMAL));
}

void fragment() {
	// UV is the measured run around the curtain wall and height above grade.
	vec2 pitch = vec2(window_type == 1 ? 3.4 : 2.05, floor_pitch);
	vec2 grid = UV / pitch;
	vec2 cell = floor(grid);
	float height_mask = city_window_coverage(grid.y,.57,.30);
	float width_mask = city_window_coverage(grid.x,.5,.443);
	float glass = height_mask * width_mask;
	float service_floor = city_window_coverage(grid.y / 5.0,.06,.036);
	float deep_mullion = city_window_coverage(grid.x / 4.0,.12,.023);
	float bay_frame = 1.0 - (1.0 - service_floor)*(1.0 - .80*deep_mullion);
	float pane = suite_hash(cell + address);
	float bank = suite_hash(floor((cell+address) / vec2(11.,4.)));
	// A single desk can remain on after its floor has shut down. A few
	// adjoining upper floors share a duty circuit, with dark panes between.
	float floor_use = suite_hash(vec2(floor(cell.y*.5),address+2.));
	float upper = smoothstep(24.,72.,UV.y);
	float duty = step(.58,bank) * step(.44,floor_use);
	// The small duty room at the breakwater stays staffed overnight.
	float control_cab = float(night_watch);
	float watch = control_cab * step(.49,bank);
	float lit_fraction = (.028 + .29*duty + .52*watch) * occupancy * mix(.33,1.,upper);
	float circuit = step(1.-lit_fraction,pane);
	// The lit back wall belongs to a room behind the pane, and slips under its
	// sill at an oblique angle. The outer glass continues to reflect the harbor.
	vec2 inside = grid - clamp(eye_slope,vec2(-2.),vec2(2.)) * .46 / pitch;
	float room = city_window_coverage(inside.x,.5,window_type==1 ? .27 : .29)
		* city_window_coverage(inside.y,.59,.145);
	float blind = city_window_coverage(inside.y,.68,.052) * smoothstep(.43,.89,pane);
	float warm_duty = step(.84, suite_hash(floor(cell / vec2(6., 3.)) + address * 2.1));
	vec3 bulb = mix(mix(vec3(.16,.42,.50), vec3(.34,.56,.66), bank), vec3(.82,.56,.32), warm_duty * .72);
	EMISSION = bulb * window_power * 1.45 * circuit * room * glass * (1.-blind*.74)
		* (.42+.36*floor_use+.22*control_cab);

	vec4 metal = texture(cladding,vec3(UV/vec2(12.,14.),1.));
	float column = suite_hash(vec2(floor(cell.x/3.),address));
	float seal = city_window_coverage(grid.x,.973,.05);
	float grime = seal*(.20+.60*column) + .35*city_window_coverage(grid.y,.295,.065)*bank;
	vec3 blue_steel = vec3(.049,.065,.079)*(.62+.56*metal.r);
	vec3 smoked = mix(vec3(.010,.022,.033),vec3(.023,.044,.062),column);
	vec3 spandrel = vec3(.021,.033,.048)*(.77+.42*bank);
	float narrow_rail = city_window_coverage(grid.y / 5.0,.101,.010);
	vec3 exposed_frame = mix(spandrel,vec3(.072,.093,.107),narrow_rail);
	ALBEDO = mix(mix(blue_steel,smoked,glass), exposed_frame, .76*bay_frame+.24*narrow_rail);
	ROUGHNESS = mix(.84+.11*metal.a, .29+.22*pane+.20*grime, glass);
	SPECULAR = mix(.075,.42-.15*grime,glass);
	METALLIC = .055*(1.-glass);
	// Small installation and flatness errors deflect the physical reflection
	// differently in neighbouring panes. Fade subpixel normals to avoid shimmer.
	float resolvable = 1.-smoothstep(.26,.98,max(fwidth(grid.x),fwidth(grid.y)));
	vec2 tilt = vec2(column-.5, suite_hash(cell+89.)-.5)*vec2(.056,.048)*resolvable;
	vec2 slope = mix((metal.gb*2.-1.)*.31,tilt,glass);
	slope += vec2(deep_mullion*.14,narrow_rail*.17)*resolvable;
	NORMAL = normalize(NORMAL+TANGENT*slope.x+BINORMAL*slope.y);
	// These panoramas were taken outside each building. Their mip level follows
	// the roughness of the glazing; the renderer still applies the dielectric Fresnel.
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	vec2 direction_uv = vec2(atan(reflected.z,reflected.x)/TAU+.5, asin(clamp(reflected.y,-1.,1.))/PI+.5);
	vec3 harbor_radiance = textureLod(harbor_reflection,direction_uv,ROUGHNESS*5.).rgb;
	RADIANCE = vec4(harbor_radiance*reflection_strength*.20,glass*(1.-.68*bay_frame)*step(.01,reflection_strength));
}
