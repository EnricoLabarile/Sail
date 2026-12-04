// A PLAIN SEE-THROUGH PICTURE OR COLOUR that bends with the curved world (Enrico, Dec 2026). It takes the place of the
// StandardMaterial3D the game used for its see-through things (clouds, the wake, the smoke, the NPCs' bubbles, the
// bomb's blast, the maelstrom, the anchor's rings…): a StandardMaterial3D can't run code on its vertices, so it
// couldn't follow the bend (curved_world.gdshaderinc). Like an unlit translucent material in Unreal.
// Its solid twin, for things that write depth (pictures cut out sharply, plain solid colours), is
// curved_unlit_cutout.gdshader.
shader_type spatial;
// unshaded: no light (there's none in the scene); cull_disabled: both faces; depth_draw_never: see-through, so it
// hides nothing behind it.
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://Assets/Post_Process/curved_world/curved_world.gdshaderinc"

uniform vec4 albedo_color : source_color = vec4(1.0);   // the colour (and how see-through it is, its alpha)
// The picture, if any: drawn sharp (nearest)…
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
// …or smoothed (linear, with mipmaps: soft pictures like the clouds). Give it to one of the two, the other stays white.
uniform sampler2D albedo_texture_smooth : source_color, filter_linear_mipmap, hint_default_white;
uniform bool use_vertex_color = false;   // the mesh's own colours (particles: the wake, the bomb's trail) times it
uniform vec2 uv_scale = vec2(1.0);       // part of the picture shown (a frame of a sheet), as StandardMaterial3D's uv1
uniform vec2 uv_offset = vec2(0.0);

void vertex() {
	// The curved world: the far ground drops away (curved_world.gdshaderinc).
	POSITION = curve_position(MODELVIEW_MATRIX, VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 colour = albedo_color * texture(albedo_texture, uv) * texture(albedo_texture_smooth, uv);
	if (use_vertex_color) {
		colour *= COLOR;
	}
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
}
