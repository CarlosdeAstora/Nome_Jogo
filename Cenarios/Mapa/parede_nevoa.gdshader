// parede_nevoa.gdshader — parede de névoa da luta do chefe (soulslike "fog gate"): véu claro que escorre para cima,
// mais denso no meio, some nas bordas. Pixelado no estilo PS1 (UV em grade). `intensidade` 0–1 = aparecer/sumir.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float intensidade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 cor : source_color = vec4(0.82, 0.84, 0.9, 1.0);
uniform float opacidade = 0.6;
uniform float pixels = 48.0;        // células por unidade de UV (grade PS1)
uniform float velocidade = 0.25;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int k = 0; k < 4; k++) { v += a * ruido(p); p *= 2.03; a *= 0.5; }
	return v;
}

void fragment() {
	vec2 uv = floor(UV * pixels) / pixels;
	float t = TIME * velocidade;
	float n = fbm(vec2(uv.x * 4.0, uv.y * 3.0 + t * 2.0) + vec2(fbm(uv * 3.0 - t), 0.0));
	// UV.y = 0 no topo do QuadMesh: some para cima (metade de cima) e nas laterais; base quase rente ao chão
	float bordas = smoothstep(0.0, 0.22, uv.x) * smoothstep(1.0, 0.78, uv.x) * smoothstep(0.0, 0.6, uv.y)
			* smoothstep(1.0, 0.96, uv.y);
	float fios = smoothstep(0.35, 0.8, n);   // véu em fiapos, com buracos
	float a = clamp((0.15 + fios) * bordas, 0.0, 1.0) * opacidade * intensidade;
	ALBEDO = cor.rgb * (0.7 + n * 0.5);
	ALPHA = a;
}
