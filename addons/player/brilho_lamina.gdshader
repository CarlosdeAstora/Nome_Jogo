// brilho_lamina.gdshader
// Brilho da Luz sagrada: material_overlay da Espada que acende SÓ a lâmina (acima de `inicio`, no eixo Y local da
// espada; a guarda e o cabo ficam abaixo). Aditivo e sem luz, com um pulso leve que corre pela lâmina.
// Os vértices tremem na mesma grade do ps1.gdshader, para o brilho não descolar da malha.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float ps1_grade;

uniform vec4 cor : source_color = vec4(1.0, 0.85, 0.45, 1.0);
/// Força do brilho (multiplica a cor; acima de 1 estoura para o branco).
uniform float intensidade = 1.8;
/// Altura (m, Y local da espada) em que a lâmina começa, e a largura da transição.
uniform float inicio = 0.22;
uniform float suave = 0.04;
/// Pulso: velocidade e quanto varia (0 = constante).
uniform float pulso_velocidade = 5.0;
uniform float pulso_variacao = 0.25;

varying float altura;

void vertex() {
	altura = VERTEX.y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (ps1_grade > 0.0) {
		vec2 grade = vec2(ps1_grade * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, ps1_grade);
		vec2 ndc = clip.xy / clip.w;
		ndc = round(ndc * grade) / grade;
		clip.xy = ndc * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	float lamina = smoothstep(inicio, inicio + suave, altura);
	float pulso = 1.0 - pulso_variacao + pulso_variacao * sin(TIME * pulso_velocidade - altura * 6.0);
	ALBEDO = cor.rgb * intensidade * pulso;
	ALPHA = lamina;
}
