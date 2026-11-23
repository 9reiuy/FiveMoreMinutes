shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/ui/tutorial_control_hint_reveal.gdshaderinc"

uniform float panel_left = 8.0;
varying float panel_x;

void vertex() {
	panel_x = VERTEX.x + panel_left;
}

void fragment() {
	COLOR.a *= tutorial_hint_reveal(panel_x);
}
