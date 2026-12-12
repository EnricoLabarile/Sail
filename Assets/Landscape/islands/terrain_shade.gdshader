// THE ISLANDS' MATERIAL (Enrico, Dec 2026, to match Project Ship): Ship's cliff texture (T_Cliff_01_C.png, as
// Ship's Terrain.tres) on the island pieces, shaded by the fake sun like the boat (fake_light.gdshaderinc), since
// Sail has no lights in the scene. With no texture it's just base_color, as before (toon_shade).
shader_type spatial;
render_mode unshaded;
#include "res://Assets/Post_Process/curved_world/curved_world.gdshaderinc"   // the curved world
#include "res://Assets/Boat/fake_light.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);   // tints the texture (white = as drawn)
// The picture, read with the mesh's own UVs (as Ship's StandardMaterial3D does). Nearest: sharp pixels.
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);   // >1 repeats the picture more times over the mesh

void vertex() {
	UV *= uv_scale;
	POSITION = curve_position(MODELVIEW_MATRIX, VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec3 picture = texture(albedo_texture, UV).rgb;
	ALBEDO = picture * base_color.rgb * fake_light(NORMAL, INV_VIEW_MATRIX);
}
