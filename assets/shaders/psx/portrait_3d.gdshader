shader_type canvas_item;
// A live face on a conversation card (Briefing.Portrait with a model: the decision log's "Live 3D
// portraits"): the character's own model, posed and moving, rendered into a picture with room round
// it (the texture), drawn here in full colour with a faint scanline (user: "full colour with
// scanline"). Inside the card it sits on a dark backdrop, cut to the card's leaning sides like the
// pictures were; outside, only the model itself shows, so the head can rise over the card's top edge
// and lean past its sides (user: "the model head can overlap/popout of the top /side of the portrait
// box"); nothing below the card's bottom edge. The listener dimmed (lit), the switch-on (power), the
// static of a new caller or a lost signal (static_amt), as on the pictures.

// Where the card is in the texture (its UV origin and size), and how far its top sits right of its
// bottom (a part of its width).
uniform vec4 card = vec4(0.0, 0.0, 1.0, 1.0);
uniform float slant : hint_range(0.0, 0.5) = 0.0;
uniform float lit : hint_range(0.0, 1.0) = 1.0;
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform float static_amt : hint_range(0.0, 1.0) = 0.0;
// The backdrop: UiKit's PANEL_SOLID, lifted toward TEAL_DIM at the top.
uniform vec3 back_low = vec3(0.012, 0.045, 0.05);
uniform vec3 back_high = vec3(0.07, 0.19, 0.18);
uniform vec3 hot = vec3(0.86, 1.0, 0.95);
// How far down the card the head may lean past its sides (a part of its height): none (user: "make
// sure their shoulders do not clip out of the boxes"); only over the top.
const float SIDE_TO = 0.0;
// How dark the scanlines are (1: none).
uniform float scanline = 0.86;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 box = (UV - card.xy) / card.zw;
	bool inside = box.y >= 0.0 && box.y <= 1.0 && box.x >= slant * (1.0 - box.y) && box.x <= 1.0 - slant * box.y;
	vec4 m = texture(TEXTURE, UV);
	// The switch-on: the picture opens from a line across the middle, over-bright, then settles.
	float open = smoothstep(0.25, 0.7, power);
	float warm = 1.0 + 1.0 * (1.0 - smoothstep(0.5, 1.0, power));
	bool shown = abs(box.y - 0.5) <= mix(0.02, 0.5, open) || box.y < 0.0;
	vec3 col;
	float a;
	if (inside) {
		vec3 back = mix(back_high, back_low, box.y);
		col = mix(back, m.rgb, m.a);
		a = 1.0;
		if (!shown) {
			col = back_low * 0.35;
		}
	} else if (box.y < 0.0 || (box.y < SIDE_TO && box.x > -0.25 && box.x < 1.25)) {
		// (past the sides only up by the head: the shoulders stay in the card)
		col = m.rgb;
		a = m.a * open;
	} else {
		col = vec3(0.0);
		a = 0.0;
	}
	// A faint scanline every other screen pixel, a little grain.
	col *= mix(scanline, 1.0, step(0.5, fract(FRAGCOORD.y * 0.5)));
	col += (hash(floor(FRAGCOORD.xy) + floor(TIME * 24.0)) - 0.5) * 0.035;
	// Static over it (a new caller, his lost signal).
	float row = floor(box.y * 50.0);
	float snow = hash(floor(FRAGCOORD.xy) * 0.73 + floor(TIME * 30.0) * 1.37);
	float band = 0.55 + 0.45 * hash(vec2(row, floor(TIME * 20.0)));
	col = mix(col, mix(back_low, hot * 0.9, snow * band), static_amt);
	col *= mix(0.35, 1.0, lit);
	col *= warm;
	if (inside && open < 0.99 && abs(box.y - 0.5) <= 0.02) {
		col = hot;
	}
	COLOR = vec4(col, a);
}
