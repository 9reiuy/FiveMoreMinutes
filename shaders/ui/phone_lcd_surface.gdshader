shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D lcd_texture : source_color, filter_nearest, repeat_disable;
#include "res://shaders/ui/phone_lcd_glass.gdshaderinc"
