// ps1.gdshader
// Visual de PlayStation 1 para modelos com textura:
//  - vértices "tremidos": a posição na tela é arredondada para uma grade grossa (sem subpixel);
//  - textura afim: sem correção de perspectiva, a textura escorrega/entorta nos polígonos;
//  - pixels nítidos (filtro Nearest) e luz calculada por vértice.
// A intensidade é global, em Project Settings › Shader Globals:
//  - ps1_grade: linhas da grade na meia altura da tela (a largura segue a proporção da tela).
//    Menor = treme mais. 0 desliga.
//  - ps1_afim: 0 = textura correta, 1 = afim total (PS1 puro).
shader_type spatial;
render_mode cull_disabled, vertex_lighting, diffuse_lambert, specular_disabled;

global uniform float ps1_grade;
global uniform float ps1_afim;

uniform sampler2D textura : source_color, filter_nearest, repeat_enable;
uniform vec4 cor : source_color = vec4(1.0);
/// Repetições da textura por unidade de UV (chão em CSG, cujo UV cobre a face inteira). Modelos: 1.
uniform vec2 escala_uv = vec2(1.0);
/// Morte queimando (QueimaMorte, por instância): 0 = normal; sobe a 1 enquanto o corpo carboniza e se desfaz em
/// blocos (com brasa na borda). Os outros modelos ficam em 0 e nada muda.
instance uniform float queima = 0.0;
/// Blocos (por metro) em que o corpo se desfaz.
const float QUEIMA_BLOCOS = 14.0;

varying vec3 uv_afim;
varying vec3 pos_mundo;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (ps1_grade > 0.0) {
		vec2 grade = vec2(ps1_grade * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, ps1_grade);
		vec2 ndc = clip.xy / clip.w;
		ndc = round(ndc * grade) / grade;
		clip.xy = ndc * clip.w;
	}
	POSITION = clip;
	// UV multiplicado por w aqui e dividido no fragment desfaz a correção de perspectiva.
	uv_afim = vec3(UV * escala_uv * clip.w, clip.w);
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ruido_bloco(vec3 p) {
	return fract(sin(dot(floor(p * QUEIMA_BLOCOS), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec2 uv = mix(UV * escala_uv, uv_afim.xy / uv_afim.z, ps1_afim);
	ALBEDO = texture(textura, uv).rgb * cor.rgb;
	if (queima > 0.0) {
		// carboniza na primeira metade; depois os blocos somem (os de ruído mais baixo primeiro), com brasa na borda
		ALBEDO = mix(ALBEDO, vec3(0.035, 0.025, 0.02), smoothstep(0.0, 0.5, queima));
		float limite = (queima - 0.35) / 0.65;
		float n = ruido_bloco(pos_mundo);
		if (n < limite) {
			discard;
		}
		float brasa = 1.0 - smoothstep(0.0, 0.06, n - limite);
		EMISSION = vec3(1.0, 0.32, 0.05) * 2.5 * brasa * step(0.0, limite)
				+ vec3(0.6, 0.15, 0.02) * 0.15 * smoothstep(0.1, 0.4, queima) * (1.0 - smoothstep(0.7, 1.0, queima));
	}
}
