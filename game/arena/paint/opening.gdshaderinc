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
	// And elbow room, whichever way it looks.
	float room = min((out_ - OPENS_RING + 0.4) * 1.6, 4.2);
	return max(ring - far, room - distance(at, eye));
}

// The seats are only as deep as the ring sees of them. Seen from behind the
// wall they sink into the dark, the more the nearer the opening is. 1 is dark.
#define UNDER_SEATS vec3(0.0300, 0.0215, 0.0175)

float behind(float opened, vec3 at) {
	return smoothstep(-4.5, -0.6, opened) * smoothstep(18.3, 18.9, length(at.xz));
}

// Columns and bowls stand on spots of their own and open as one. The bays
// are modelled about the middle of the arena and open stone by stone.
vec3 opens_at(vec3 at, vec3 origin) {
	return length(origin.xz) > 1.0 ? vec3(origin.x, at.y, origin.z) : at;
}
