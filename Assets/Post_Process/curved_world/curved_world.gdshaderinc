// THE CURVED WORLD, in the materials (Enrico, Dec 2026): Animal Crossing's "rolling log". Every shader of the
// world includes this file (like a Material Function in Unreal) and calls curve_position() at the end of its
// vertex(): each vertex north of the point the camera looks at is lowered by the square of its distance from it,
// so the far ground drops away over the top of the screen as if the world were a big log rolling under her.
// South of that point (the bottom of the screen) the world stays flat: bending it too would open a gap of sky there.
// Only the look: collisions, Land's rays and the game's sums stay flat.
//
// Its two numbers are Shader Globals (Project Settings > Shader Globals, like a Material Parameter Collection):
//   world_curve: how much it bends (metres of drop per metre squared; 0 = flat). 0 in the project settings, so the
//                editor stays flat; boat_camera.gd sets it when the game starts (its export world_curve).
//   curve_focus: the middle of the bend, the point the camera looks at; boat_camera.gd sends it every frame.
global uniform float world_curve;
global uniform vec3 curve_focus;

// How far a point of the world drops, in metres (north is -z: only points north of the focus drop).
float curve_drop(vec3 world_point) {
	float north = max(0.0, curve_focus.z - world_point.z);
	return world_curve * north * north;
}

// The vertex's place on the screen with the bend. Call it at the very end of vertex():
//     POSITION = curve_position(MODELVIEW_MATRIX, VERTEX, INV_VIEW_MATRIX, VIEW_MATRIX, PROJECTION_MATRIX);
// It works out where the vertex is in the world (also for pictures that turn to the camera, which change
// MODELVIEW_MATRIX themselves), lowers it, and turns it into the screen position Godot draws with.
vec4 curve_position(mat4 modelview, vec3 vertex, mat4 inv_view, mat4 view, mat4 projection) {
	vec3 world_point = (inv_view * modelview * vec4(vertex, 1.0)).xyz;
	world_point.y -= curve_drop(world_point);
	return projection * view * vec4(world_point, 1.0);
}

// For the screen effects (fog, cloud shadows): where a line of sight from `from` going `way` meets the bent sea
// (height `level` before the bend). South of the focus the sea is flat: if the line meets the flat sea there,
// that's the answer. North of it the bent sea is y = level - world_curve * (z - focus z)^2, so the meeting point
// is the answer of a quadratic; the nearer answer in front of the camera is the one seen.
// The answer's w is 1 if the line meets the sea, 0 if it goes past it (it sees only the sky beyond the world's edge).
vec4 meet_curved_sea(vec3 from, vec3 way, float level) {
	if (abs(way.y) > 0.0000001) {
		float flat_along = (level - from.y) / way.y;
		vec3 flat_point = from + way * flat_along;
		if (flat_along > 0.0 && flat_point.z >= curve_focus.z) {
			return vec4(flat_point, 1.0);        // on the flat, southern side
		}
	}
	float a_z = from.z - curve_focus.z;
	float qa = world_curve * way.z * way.z;
	float qb = way.y + 2.0 * world_curve * a_z * way.z;
	float qc = from.y - level + world_curve * a_z * a_z;
	float along;
	float hit = 1.0;
	if (abs(qa) < 0.0000001) {
		along = -qc / qb;                        // no bend (or looking straight down): a plain flat sea
	} else {
		float d = qb * qb - 4.0 * qa * qc;
		if (d < 0.0) {
			along = -qc / qb;                    // the line misses the sea (only sky): any point will do
			hit = 0.0;
		} else {
			float root = sqrt(d);
			float t1 = (-qb - root) / (2.0 * qa);
			float t2 = (-qb + root) / (2.0 * qa);
			along = t1 > 0.0 ? min(t1, t2 > 0.0 ? t2 : t1) : t2;
			if (along < 0.0) {
				hit = 0.0;                       // both answers behind the camera
			}
		}
	}
	return vec4(from + way * along, hit);
}
