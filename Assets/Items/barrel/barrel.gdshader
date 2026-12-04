// A BARREL's look: a flat picture lying on the water, showing a flipbook (frames_x across, frames_y down in one
// picture, barrel.png, Enrico's to redraw), played in a loop at fps; each barrel starts at its own frame (phase),
// so they don't all rock together. Sharp pixels (nearest), a solid pixel or nothing (alpha_cut).
// (In Unreal: an unlit masked material with a Flipbook node.)
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;   // no light; both faces; no ink outline round it
// As the sea: never drawn where the boat's mask is (her inside, below the water line).
stencil_mode read, compare_not_equal, 1;
#include "res://Assets/Post_Process/curved_world/curved_world.gdshaderinc"   // the curved world (Enrico, Dec 2026)

uniform sampler2D barrel_tex : source_color, filter_nearest, repeat_disable;   // the flipbook picture
uniform int frames_x = 4;       // frames across the picture…
uniform int frames_y = 4;       // …and down
uniform float fps = 8.0;        // frames a second
uniform float phase = 0.0;      // where in the flipbook this barrel starts (a frame number, set by barrel.gd)
uniform float alpha_cut = 0.5;  // see-through below this, solid above

void vertex() {
	// The curved world: the far ground drops away (curved_world.gdshaderinc).
	POSITION = curve_position(MODELVIEW_MATRIX, VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	// Which frame now, and where it sits in the picture (its column and row).
	int count = frames_x * frames_y;
	int f = int(TIME * fps + phase) % count;
	vec2 cell = vec2(float(f % frames_x), float(f / frames_x));
	vec4 picture = texture(barrel_tex, (cell + UV) / vec2(float(frames_x), float(frames_y)));
	if (picture.a < alpha_cut) {
		discard;
	}
	ALBEDO = picture.rgb;
	ALPHA = 1.0;    // writing ALPHA puts it with the see-through things, drawn after the sea
}
