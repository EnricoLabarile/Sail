// A PLAIN SOLID PICTURE OR COLOUR that bends with the curved world (Enrico, Dec 2026): the solid twin of
// curved_unlit.gdshader. It takes the place of the StandardMaterial3D the game used for its solid things (pictures
// cut out sharply, alpha scissor: the urchin, the spikes, the key, the mine, the merchant, the castaway's raft; and
// plain colours: the pickups' disc and rim, the lever's rope, the sign, the anchor's chain, the black blink).
// A pixel is either drawn whole or not at all, so it writes depth: things behind it are hidden and the ink outline
// goes round it. Like an unlit masked material in Unreal.
shader_type spatial;
// unshaded: no light (there's none in the scene); cull_disabled: both faces.
render_mode unshaded, cull_disabled;
#include "res://Assets/Post_Process/curved_world/curved_world.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);   // the colour
// The picture, if any: drawn sharp (nearest).
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;   // pixels less solid than this aren't drawn at all
uniform vec2 uv_scale = vec2(1.0);       // part of the picture shown (a frame of a sheet), as StandardMaterial3D's uv1
uniform vec2 uv_offset = vec2(0.0);

void vertex() {
	// The curved world: the far ground drops away (curved_world.gdshaderinc).
	POSITION = curve_position(MODELVIEW_MATRIX, VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 colour = albedo_color * texture(albedo_texture, UV * uv_scale + uv_offset);
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
