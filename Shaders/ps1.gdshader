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

varying vec3 uv_afim;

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
}

void fragment() {
	vec2 uv = mix(UV * escala_uv, uv_afim.xy / uv_afim.z, ps1_afim);
	ALBEDO = texture(textura, uv).rgb * cor.rgb;
}
