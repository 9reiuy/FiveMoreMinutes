shader_type sky;
// The horizon and long industrial luminaires live in the sky's radiance
// cubemap. Their reflections turn with the normal of each metal facet.
void sky(){
	vec3 d=EYEDIR;
	float high=smoothstep(.07,.93,d.y);
	float horizon=exp(-abs(d.y)*3.);
	vec3 cloud=mix(vec3(.005,.013,.021),vec3(.015,.032,.045),high);
	cloud+=vec3(.044,.092,.075)*horizon;
	if (AT_CUBEMAP_PASS) {
		float az=atan(d.z,d.x);
		float stripe=.5+.5*cos(az*9.+.72);
		float canopy=smoothstep(.45,.96,stripe);
		cloud+=vec3(.14,.34,.27)*exp(-abs(d.y-.165)*9.)*(.3+.7*stripe);
		cloud+=vec3(.40,.67,.63)*exp(-abs(d.y-.54)*19.)*(.21+.79*canopy);
		cloud+=vec3(.46,.247,.092)*exp(-abs(d.y+.175)*14.)*(1.-canopy);
		cloud+=vec3(.052,.097,.126)*smoothstep(.23,.92,d.y);
	}
	COLOR=cloud;
}
