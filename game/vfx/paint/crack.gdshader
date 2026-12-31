shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A crack in the floor. The mesh knows its centre line and, in CUSTOM0, how
// far to either side of it the edge lies, so one mesh serves the crack while
// it runs out and while it closes: nothing is cut again.

uniform vec4 colour : source_color = vec4(0.2, 0.15, 0.13, 1.0);
// How far along its length the crack has run, 0 to 1.
instance uniform float grown = 1.0;
// How wide it gapes against how wide it was drawn.
instance uniform float open = 1.0;

void vertex() {
	VERTEX = VERTEX * grown + CUSTOM0.xyz * open;
}

void fragment() {
	ALBEDO = colour.rgb;
}
