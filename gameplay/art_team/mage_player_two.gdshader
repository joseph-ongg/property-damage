shader_type canvas_item;

void fragment() {
	vec4 pixel = COLOR;
	// Swap the blue robe palette for red while preserving fire and facial details.
	if (pixel.b > pixel.g && pixel.b > pixel.r + 0.09) {
		pixel.rgb = pixel.bgr;
	}
	COLOR = pixel;
}
