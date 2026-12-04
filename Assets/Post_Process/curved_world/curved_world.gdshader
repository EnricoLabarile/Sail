// CURVED WORLD (Enrico, Dec 2026): the "rolling log" look of Animal Crossing. The world seems to curve away from
// the camera: the further up the screen, the more the ground is squeezed and drops down, and at the very top the
// world falls off its edge and the sky (sky_color) shows behind it.
// A screen effect (in Unreal: a post-process material that moves the UVs), not a bend of every material: the camera
// looks almost straight down, so bending the finished picture is enough and no material had to change.
// It sits on a ColorRect over the whole game view, on a CanvasLayer (91) that game_view.gd makes at start: after the
// world (and the tilt-shift, 90), under the controls (95) so they stay straight, and under the dither (100), which
// turns the result into its dots. Its numbers are on the GameView node (curve_*), sent here by game_view.gd.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;   // the world as drawn so far
uniform float strength = 0.4;        // how much it curves: 0 = flat, 1 = the top half of the world squeezed into half its height
uniform float curve_from = 0.5;      // where the curve starts, as a share of the screen's height from the top (0.5 = the middle)
uniform vec3 sky_color : source_color = vec3(0.92, 0.9, 0.86);   // what's seen where the world has fallen away

void fragment() {
	vec2 uv = SCREEN_UV;
	// Below the starting line nothing changes: the picture as it is.
	if (uv.y < curve_from && curve_from > 0.0) {
		// 1. How far up from the starting line this row is, 0 (on it) .. 1 (the top of the screen).
		float up = (curve_from - uv.y) / curve_from;
		// 2. On a curved world the ground there has dropped down, so the row shows ground from further up the flat
		//    picture: further each row, more and more (squared), which squeezes the far ground like a curve.
		float up_in_picture = up + strength * up * up;
		uv.y = curve_from - up_in_picture * curve_from;
	}
	// 3. Past the top of the picture there's no more world: the sky.
	if (uv.y < 0.0) {
		COLOR = vec4(sky_color, 1.0);
	} else {
		COLOR = vec4(texture(screen_tex, uv).rgb, 1.0);
	}
}
