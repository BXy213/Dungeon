shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grass : source_color, repeat_enable, filter_linear;
uniform sampler2D path : source_color, repeat_enable, filter_linear;
uniform sampler2D trail_field : repeat_disable, filter_linear;
uniform vec2 map_size;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .1030, .0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1,0)), t.x),
			   mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), t.x), t.y);
}

// Crossfade to a second part of the tile only near its edges.
vec3 tile(sampler2D tex, vec2 uv) {
	vec2 edge = abs(fract(uv) - 0.5);
	float seam = smoothstep(.38, .495, max(edge.x, edge.y));
	return mix(texture(tex, uv).rgb, texture(tex, uv + .5).rgb, seam);
}

void fragment() {
	vec2 p = floor(world * .5) * 2.0;
	float field = (texture(trail_field, p / map_size).r - .5) * 128.0;
	float verge = field + (noise(p / 83.) - .5) * 32.
						+ (noise(p / 13.) - .5) * 22.
						+ (hash(floor(p / vec2(4., 3.))) - .5) * 11.;
	float shade = noise(p / 182.);
	vec3 lawn = tile(grass, p / 472.);
	lawn *= mix(vec3(.74, .92, 1.09), vec3(1.03, 1.0, .97), shade);
	vec3 dirt = tile(path, p / 388.);
	dirt *= mix(vec3(1.02, 1.04, 1.10), vec3(.88, .87, .82), smoothstep(-36., 2., verge));
	vec3 color = mix(dirt, lawn, .48 * smoothstep(-13., 13., verge) + .52 * step(0., verge));
	COLOR = vec4(color, 1.);
}
