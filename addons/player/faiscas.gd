# faiscas.gd
# Efeito de faíscas de aço (deflect / bloqueio), no estilo PS1: poucas partículas quadradas, sem
# iluminação, cor forte, mais um clarão de luz de poucos quadros. Criado inteiro por código e
# apagado sozinho ao terminar. Uso: Faiscas.emitir(no_qualquer, posicao, direcao, Faiscas.DEFLECT)
class_name Faiscas
extends Node3D

## Preset do deflect: estouro rápido e claro, amarelo-branco.
const DEFLECT := {
	"quantidade": 40, "duracao": 0.4, "velocidade": Vector2(2.0, 4.5), "abertura": 80.0,
	"gravidade": 10.0, "tamanho": 0.055, "clarao": 0.45,
	"cores": [Color(1, 1, 0.9, 1), Color(1.0, 0.85, 0.25, 1), Color(1.0, 0.4, 0.05, 0)],
	"luz_cor": Color(1.0, 0.9, 0.6), "luz_energia": 4.0, "luz_alcance": 3.0, "luz_duracao": 0.08,
}
## Preset do bloqueio: menos faíscas, mais lentas e alaranjadas, clarão fraco.
const BLOQUEIO := {
	"quantidade": 12, "duracao": 0.3, "velocidade": Vector2(1.0, 2.4), "abertura": 75.0,
	"gravidade": 9.0, "tamanho": 0.04, "clarao": 0.0,
	"cores": [Color(1.0, 0.7, 0.3, 1), Color(0.95, 0.4, 0.08, 1), Color(0.5, 0.12, 0.04, 0)],
	"luz_cor": Color(1.0, 0.55, 0.2), "luz_energia": 1.2, "luz_alcance": 1.8, "luz_duracao": 0.06,
}

## Preset do sangue (golpe físico que passou dano): gotas vermelho-escuras, sem luz, num jato para longe de quem
## bateu, que caem pesadas (pouco amortecimento) e somem perto do chão.
const SANGUE := {
	"quantidade": 28, "duracao": 0.7, "velocidade": Vector2(1.2, 3.2), "abertura": 35.0,
	"gravidade": 12.0, "tamanho": 0.07, "clarao": 0.0, "amortecimento": Vector2(0.3, 1.2),
	# Opacas até o fim (somem encolhendo): meio transparentes ficavam rosadas sobre o chão claro.
	"cores": [Color(0.75, 0.03, 0.02, 1), Color(0.5, 0.01, 0.01, 1), Color(0.3, 0.0, 0.0, 1)],
	"luz_energia": 0.0,
}

static var _malha_cache: Dictionary = {}


## Cria o efeito em `posicao` (global), com as faíscas saindo em torno de `direcao`.
static func emitir(referencia: Node, posicao: Vector3, direcao: Vector3, preset: Dictionary) -> Faiscas:
	var efeito := Faiscas.new()
	var raiz := referencia.get_tree().current_scene if referencia.get_tree().current_scene else referencia.get_tree().root
	raiz.add_child(efeito)
	efeito.global_position = posicao
	efeito._montar(direcao, preset)
	return efeito


func _montar(direcao: Vector3, p: Dictionary) -> void:
	var particulas := CPUParticles3D.new()
	particulas.one_shot = true
	particulas.emitting = false
	particulas.amount = p.quantidade
	particulas.lifetime = p.duracao
	particulas.lifetime_randomness = 0.5
	particulas.explosiveness = 1.0
	particulas.local_coords = false
	particulas.direction = direcao.normalized() if direcao.length() > 0.001 else Vector3.UP
	particulas.spread = p.abertura
	particulas.initial_velocity_min = p.velocidade.x
	particulas.initial_velocity_max = p.velocidade.y
	particulas.gravity = Vector3.DOWN * p.gravidade
	var amortecimento: Vector2 = p.get("amortecimento", Vector2(3.0, 8.0))
	particulas.damping_min = amortecimento.x
	particulas.damping_max = amortecimento.y
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradiente.colors = PackedColorArray(p.cores)
	particulas.color_ramp = gradiente
	var encolher := Curve.new()
	encolher.add_point(Vector2(0, 1))
	encolher.add_point(Vector2(1, 0.3))
	particulas.scale_amount_curve = encolher
	particulas.mesh = _malha(p.tamanho)
	particulas.finished.connect(queue_free)
	add_child(particulas)
	particulas.restart()

	if p.luz_energia > 0.0:
		var luz := OmniLight3D.new()
		luz.light_color = p.luz_cor
		luz.light_energy = p.luz_energia
		luz.omni_range = p.luz_alcance
		luz.shadow_enabled = false
		add_child(luz)
		create_tween().tween_property(luz, ^"light_energy", 0.0, p.luz_duracao)
	if p.clarao > 0.0:
		_criar_clarao(p.clarao, p.luz_duracao * 1.5)


## Estrela branca no ponto de contato: abre e some em poucos quadros (o "tchiing" do deflect).
func _criar_clarao(tamanho: float, duracao: float) -> void:
	var gradiente := Gradient.new()
	gradiente.offsets = PackedFloat32Array([0.0, 0.18, 0.5])
	gradiente.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 0.95, 0.6, 0.85), Color(1, 0.8, 0.3, 0)])
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 16
	textura.height = 16
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.albedo_texture = textura
	material.no_depth_test = true
	var quad := QuadMesh.new()
	quad.size = Vector2(tamanho, tamanho)
	var clarao := MeshInstance3D.new()
	clarao.mesh = quad
	clarao.material_override = material
	clarao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clarao.scale = Vector3.ONE * 0.5
	add_child(clarao)
	var tw := clarao.create_tween().set_parallel()
	tw.tween_property(clarao, ^"scale", Vector3.ONE * 1.2, duracao)
	tw.tween_property(material, ^"albedo_color:a", 0.0, duracao).set_ease(Tween.EASE_IN)


## Quadradinho opaco sempre de frente para a câmera, sem luz (cache por tamanho). Mistura normal, e não aditiva:
## a aditiva some contra fundos claros.
static func _malha(tamanho: float) -> QuadMesh:
	if _malha_cache.has(tamanho):
		return _malha_cache[tamanho]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(tamanho, tamanho)
	quad.material = material
	_malha_cache[tamanho] = quad
	return quad
