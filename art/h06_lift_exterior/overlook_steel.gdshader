shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D finish_map : source_color, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D metal_normal : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D rough_map : repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D cloud : source_color, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D pits : hint_normal, repeat_enable, filter_nearest_mipmap_anisotropic;
uniform vec3 coat : source_color;
uniform vec2 plate;
uniform float rough;
uniform float clad;
uniform float ox;
uniform float seam;
varying vec3 metres;
varying vec3 face;
varying mat3 surface_to_eye;
void vertex(){
	metres = VERTEX;
	face = NORMAL;
	surface_to_eye=mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX;
}
float lot(vec2 q){
	vec3 k=fract(q.xyx*vec3(.1031,.1091,.1379));
	k+=dot(k,k.yzx+19.91);
	return fract((k.x+k.y)*k.z);
}
void fragment(){
	vec3 n=normalize(face);
	vec3 u=normalize(cross(abs(n.y)>.84?vec3(0.,0.,-1.):vec3(0.,1.,0.),n));
	vec3 v=cross(n,u);
	vec2 d=vec2(dot(metres,u),dot(metres,v));
	vec2 panel=d/plate + vec2(.17,.29);
	vec2 inner=fract(panel);
	vec2 clearance=min(inner,1.-inner)*plate;
	vec2 aa=clamp(fwidth(d)*.43,.007,1.45);
	float stock=lot(floor(panel));
	float side=abs(n.y);
	vec2 edge=1.-smoothstep(-aa,.105+aa,clearance);
	edge*=seam*min(vec2(1.),vec2(.38)/aa);
	float joint=max(edge.x,edge.y);
	vec2 crease=(1.-smoothstep(.012-aa,.29+aa,clearance))*(1.-edge)*seam;
	vec2 metal_uv=d*vec2(.074,.109);
	vec4 scan=texture(finish_map,metal_uv);
	float grain=texture(rough_map,metal_uv).r;
	float scale=texture(cloud,d*vec2(.032,.021)+.21).g;
	float stains=texture(cloud,d*vec2(.111,.012)).r;
	float drain=exp(-1.6*clearance.y)+.26*exp(-.64*clearance.x);
	float patina=smoothstep(.19,.52,.58*scale+.81*stains+.31*drain+.19*stock);
	float corrosion=clamp(ox*patina,.0,.85);
	float wet=clamp(.20+.47*side+.83*(scale-.22)+.65*(stains-.24)+.27*drain-.48*corrosion,.04,.99);
	vec3 pigment=coat*clamp(.84+1.4*(scan.g-.4)+.42*(grain-.45)+.32*stock,.43,1.56);
	pigment=mix(pigment,pigment*vec3(.24,.65,.52)+vec3(.019,.016,.003),corrosion);
	ALBEDO=pigment*(1.-.32*wet)*(1.-.62*joint);
	METALLIC=clamp(clad-.36*corrosion-.26*joint,.09,.98);
	float decking=smoothstep(.51,.59,rough)*smoothstep(.81,.985,side);
	ROUGHNESS=clamp(rough+.24*(grain-.53)+.24*corrosion-.208*wet+.09*stock+.21*joint+.134*decking,.205,.86);
	SPECULAR=.47;
	CLEARCOAT=wet*.42*(1.-.8*decking);
	CLEARCOAT_ROUGHNESS=.24+.19*(1.-wet);
	vec2 metal=texture(metal_normal,metal_uv).rg*2.-1.;
	vec2 loss=texture(pits,d*.065).rg*2.-1.;
	vec2 slope=metal*(.34+.26*corrosion)+loss*(.18+.37*corrosion);
	slope+=sign(.5-inner)*crease*.36;
	slope+=vec2(stock-.5,lot(floor(panel)+3.)-.5)*seam*.062;
	NORMAL=normalize(NORMAL+surface_to_eye*(u*slope.x+v*slope.y));
}
