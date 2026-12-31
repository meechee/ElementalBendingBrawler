// The stands open up round a camera that backs into them. A fighter with
// their back to the rim leaves the camera no room on the sand, so it goes on
// back through the wall, and whatever of the rim lies between it and the ring
// is left out of its picture. Only what is drawn changes, and only for that
// camera: the stands keep their shadows and stay solid.

// 1 on the wall, the seats, the columns and the bowls. 0 on all else.
uniform float opens = 0.0;

// The ring, a hand short of the wall's coping, which stands out from it.
#define OPENS_RING 17.9

// How far inside the opening a spot is, in metres. Below 0 it is drawn.
float opening(vec3 at, vec3 eye) {
	float out_ = length(eye.xz);
	if (opens < 0.5 || out_ < OPENS_RING - 0.4) {
		return -1000.0;
	}
	vec2 way = at.xz - eye.xz;
	float far = max(length(way), 0.001);
	// Along the line of sight to it, seen from above: how far to the ring, or
	// past it, to where the line comes nearest to the ring. Until there every
	// stone is seen from behind.
	float nearest = -dot(eye.xz, way / far);
	float inside = OPENS_RING * OPENS_RING - out_ * out_ + nearest * nearest;
	float ring = out_ > OPENS_RING ? nearest - sqrt(max(inside, 0.0)) : 0.0;
	// And elbow room, whichever way it looks. Straight up and down, or the
	// foot of a stone would be left hanging where its top is gone.
	float room = min((out_ - OPENS_RING + 0.4) * 1.6, 4.2);
	return max(ring, room) - far;
}

// What stands on a spot of its own, a column or a bowl with its fire, is a metre
// through and opens as one, so it goes a metre sooner. A bowl that kept up with
// the stones round it came up whole beside the camera, without its fire, and
// was gone again as a fighter with their back to the rim looked about.
float opening_round(vec3 origin, vec3 eye) {
	return opening(origin, eye) + 1.0;
}

// The seats are only as deep as the ring sees of them. Seen from behind the
// wall they sink into the dark, the more the nearer the opening is. 1 is dark.
#define UNDER_SEATS vec3(0.0520, 0.0420, 0.0290)

float behind(float opened, vec3 at) {
	return smoothstep(-4.5, -0.6, opened) * smoothstep(18.3, 18.9, length(at.xz));
}

// The recesses the six fire bowls stand in: how far out a bowl is, how far
// either side the recess reaches (radians), and where it ends.
#define BOWL_AT 19.25
#define RECESS 0.105
#define RECESS_ENDS 20.8
#define SOONER 2.6

// The lowest seats, and whoever sits there, go this much sooner than the wall
// before them. They are made to be seen over it, and end in the air below. Not
// so beside the gates.
float seats_sooner(vec3 at) {
	float out_ = length(at.xz);
	return SOONER * smoothstep(18.9, 19.3, out_) * step(out_, 21.6) * step(3.6, abs(at.x));
}

// The same for a spot on something built of stone that stands at `origin`.
// Columns and bowls stand on spots of their own and open as one. The bays,
// modelled about the middle of the arena, open stone by stone; only a recess
// goes with its bowl, or it would hang there alone with the wall round it gone.
float opening_of(vec3 at, vec3 origin, vec3 eye) {
	if (opens < 0.5 || length(eye.xz) < OPENS_RING - 0.4) {
		return -1000.0;
	}
	if (length(origin.xz) > 1.0) {
		return opening_round(origin, eye);
	}
	float opened = opening(at, eye);
	float out_ = length(at.xz);
	float sooner = seats_sooner(at);
	if (out_ < RECESS_ENDS) {
		// Every other bay has a bowl: 30, 90, 150 degrees and so on.
		float bay = PI / 3.0;
		float middle = (floor(atan(at.x, at.z) / bay) + 0.5) * bay;
		vec3 bowl = vec3(sin(middle), 0.0, cos(middle));
		// The recess too, and the wall up to it a metre later for each metre,
		// so that the last of it goes in one piece and leaves no splinter.
		float beside = abs(at.x * bowl.z - at.z * bowl.x) - RECESS * out_;
		sooner = max(sooner, SOONER - max(beside, 0.0));
		if (beside < 0.0) {
			opened = max(opened, opening(bowl * BOWL_AT, eye));
		}
	}
	return opened + sooner;
}
