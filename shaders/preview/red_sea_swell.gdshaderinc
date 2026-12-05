// Metres and seconds in the harbor's world coordinates. Each wave moves a
// surface particle in an orbit: horizontal compression steepens its crest.
void ocean_packet(vec2 p, float at, vec2 d, float k, float amplitude, float orbit, float seed,
		inout vec3 displacement, inout vec3 tangent_x, inout vec3 tangent_z) {
	vec2 crosswind = vec2(-d.y,d.x);
	float across = dot(p,crosswind)*k;
	float along = dot(p,d)*k;
	float side = across*.19 + seed + at*.073;
	float side2 = across*.09 - seed*1.81;
	float envelope_phase = along*.21 - at*sqrt(9.81*k)*.105 + seed + .68*cos(side);
	float along_group = .5+.5*cos(envelope_phase);
	float across_group = .5+.5*cos(.37*across+.64*sin(side2)+seed*.69);
	float envelope = amplitude*(.23+.77*along_group*(.39+.61*across_group));
	vec2 envelope_slope = amplitude*.77*k*(
		-.5*sin(envelope_phase)*(.21*d-.1292*sin(side)*crosswind)*(.39+.61*across_group)
		- .305*along_group*sin(.37*across+.64*sin(side2)+seed*.69)*(.37+.0576*cos(side2))*crosswind);
	float phase = along-at*sqrt(9.81*k)+seed + 1.32*sin(side)+.67*sin(side2);
	vec2 phase_slope = k*(d+crosswind*(.2508*cos(side)+.0603*cos(side2)));
	float sn = sin(phase), cs = cos(phase);
	// The second Stokes harmonic concentrates the ridge above a broader hollow.
	vec3 particle = vec3(d.x*orbit*cs,sn-.16*cos(2.0*phase),d.y*orbit*cs);
	vec3 phase_tangent = envelope*vec3(-d.x*orbit*sn,cs+.32*sin(2.0*phase),-d.y*orbit*sn);
	displacement += envelope*particle;
	tangent_x += phase_tangent*phase_slope.x+particle*envelope_slope.x;
	tangent_z += phase_tangent*phase_slope.y+particle*envelope_slope.y;
}

void ocean_frame(vec2 p, float at, out vec3 displacement, out vec2 slope, out float compression) {
	displacement = vec3(0.0);
	vec3 tx = vec3(1.0,0.0,0.0), tz = vec3(0.0,0.0,1.0);
	ocean_packet(p,at,vec2(.714,.700),.31,.94,.46,4.0,displacement,tx,tz);
	ocean_packet(p,at,vec2(.359,.933),.53,.35,.44,5.8,displacement,tx,tz);
	ocean_packet(p,at,vec2(.961,.277),.97,.139,.50,.9,displacement,tx,tz);
	ocean_packet(p,at,vec2(-.452,.892),1.86,.056,.60,2.1,displacement,tx,tz);
	vec3 n = cross(tz,tx);
	slope = -n.xz/max(n.y,.22);
	compression = 1.0-n.y;
}

vec3 ocean_displacement(vec2 rest_xz, float at_seconds) {
	vec3 displacement;
	vec2 slope;
	float compression;
	ocean_frame(rest_xz,at_seconds,displacement,slope,compression);
	return displacement;
}
