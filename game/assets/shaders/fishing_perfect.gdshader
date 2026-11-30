shader_type canvas_item;

uniform float reflection_x = -24.0;
varying vec2 label_position;

void vertex() {
	label_position = VERTEX;
}

void fragment() {
	// Leave the label's dark shadow intact.
	if (COLOR.r > 0.5) {
		vec2 pixel = floor(label_position * 0.5) * 2.0;
		float vertical = smoothstep(13.0, 38.0, pixel.y);
		vec3 gold = mix(vec3(1.0, 0.91, 0.63), vec3(0.91, 0.56, 0.16), vertical);
		float diagonal = pixel.x + (pixel.y - 26.0) * 0.7;
		float shine = 1.0 - smoothstep(3.0, 20.0, abs(diagonal - reflection_x));
		COLOR.rgb = mix(gold, vec3(1.0, 0.99, 0.91), shine);
	}
}
