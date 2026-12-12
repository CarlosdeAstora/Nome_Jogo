// ceu_lua_sangue.gdshader — céu da colina (concept "Cavaleiro sob a Lua de Sangue"): nuvens cinza-chumbo pesadas,
// movendo devagar, e uma lua vermelha enorme e manchada com um halo avermelhado. Pixelado (direção arredondada numa
// grade), sem texturas: o ruído é calculado aqui.
// A lua fica no infinito: ela só "encosta" na ponta da torre ao longo de uma linha de visão. Ela é posta no eixo da
// escadaria (lua_azimute = direção do caminho, lua_elevacao = ângulo da ponta da torre visto da subida).
shader_type sky;

uniform vec3 cor_ceu : source_color = vec3(0.15, 0.15, 0.16);
uniform vec3 cor_nuvem_clara : source_color = vec3(0.33, 0.32, 0.32);
uniform vec3 cor_nuvem_escura : source_color = vec3(0.07, 0.07, 0.08);
uniform vec3 cor_horizonte : source_color = vec3(0.12, 0.11, 0.12);
uniform vec3 cor_lua : source_color = vec3(0.66, 0.22, 0.18);
uniform vec3 cor_mar_lua : source_color = vec3(0.40, 0.10, 0.09);
uniform vec3 cor_halo : source_color = vec3(0.45, 0.13, 0.11);
/// Graus acima do horizonte.
uniform float lua_elevacao = 40.0;
/// Graus; 0 = norte (-Z), 90 = leste (+X).
uniform float lua_azimute = 0.0;
/// Raio aparente (graus). Na concept a lua é enorme.
uniform float lua_raio = 7.5;
uniform float halo_raio = 24.0;
uniform float halo_forca = 0.75;
/// Quanto as nuvens passam na frente da lua (0 = nada).
uniform float nuvens_sobre_lua = 0.4;
/// Resolução angular do pixelado (maior = pixels menores).
uniform float pixels = 200.0;
uniform float velocidade_nuvens = 0.006;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float ruido(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(round(EYEDIR * pixels) / pixels);
	float el = radians(lua_elevacao);
	float az = radians(lua_azimute);
	vec3 dl = normalize(vec3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)));

	// Nuvens numa "cúpula" achatada (perspectiva: menores perto do horizonte).
	vec2 plano = d.xz / max(d.y + 0.18, 0.06);
	float t = TIME * velocidade_nuvens;
	float n = fbm(vec3(plano * 1.1 + vec2(t, t * 0.4), t * 0.3));
	float n2 = fbm(vec3(plano * 2.7 - vec2(t * 1.6, 0.0), 5.0));
	float nuvem = smoothstep(0.42, 0.78, n * 0.7 + n2 * 0.4);
	vec3 cor = mix(cor_nuvem_escura, cor_ceu, smoothstep(0.25, 0.6, n));
	cor = mix(cor, cor_nuvem_clara, nuvem * 0.85);
	cor = mix(cor, cor_horizonte, smoothstep(0.25, 0.0, d.y));

	// Halo avermelhado em volta da lua, mais forte nas nuvens.
	float ang = degrees(acos(clamp(dot(d, dl), -1.0, 1.0)));
	float halo = exp(-pow(ang / halo_raio, 2.0) * 2.0) * halo_forca;
	cor = mix(cor, cor_halo * (0.55 + 0.8 * nuvem), halo);

	if (ang < lua_raio) {
		vec3 u = normalize(cross(dl, vec3(0.0, 1.0, 0.0)));
		vec3 v = cross(u, dl);
		vec2 q = vec2(dot(d, u), dot(d, v)) / sin(radians(lua_raio));
		float mares = fbm(vec3(q * 2.2, 11.0));
		float crateras = fbm(vec3(q * 8.0, 3.0));
		vec3 cl = mix(cor_lua, cor_mar_lua, smoothstep(0.42, 0.62, mares));
		cl *= 0.8 + 0.4 * crateras;
		cl *= 0.7 + 0.3 * sqrt(max(0.0, 1.0 - dot(q, q)));
		cor = mix(cl, cor, nuvem * nuvens_sobre_lua);
	}
	if (d.y < 0.0) {
		cor = cor_horizonte * 0.6;
	}
	COLOR = cor;
}
