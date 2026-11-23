shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, fog_disabled;

#define CRT_SELECTED_FEED
#include "res://shaders/ui/screen_wall_crt.gdshaderinc"
