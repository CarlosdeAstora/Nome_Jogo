@tool
class_name FogoVentre
extends Node3D
## Labareda dentro da boca do ventre do Cultista de Moloch: partículas de fogo (quadradinhos sem luz, aditivos,
## estilo PS1) subindo do fundo da cavidade + luz laranja que tremula. Tudo criado por código.
## Fica como filho de um BoneAttachment3D (osso Chest): no _ready ele se põe em `posicao_repouso` (espaço do rig, em
## repouso), então não depende de a importação reorientar o osso.
## `intensidade` escala tudo (1 = brasa acesa no idle). #insira aqui: o ataque de cuspir fogo pode subir a intensidade.
## #insira aqui o arquivo de áudio (crepitar em loop).

@export var posicao_repouso: Vector3 = Vector3(0.0, 1.38, 0.24)   ## fundo da cavidade (rig: x, y = altura, z = frente)
@export var posicao_luz: Vector3 = Vector3(0.0, 0.10, 0.22)       ## da luz, relativa ao fogo (à frente da boca)
@export_range(0.0, 3.0) var intensidade: float = 1.0:
	set(v):
		intensidade = v
		_aplicar_intensidade()
@export var cor_luz: Color = Color(1.0, 0.5, 0.15)
@export var energia_luz: float = 1.6
@export var alcance_luz: float = 2.6
@export var tremor_luz: float = 0.35      ## variação da energia (fração)
@export var quantidade: int = 28
@export var vida_particula: float = 0.55
@export var tamanho_particula: float = 0.07
@export var caixa_emissao: Vector3 = Vector3(0.07, 0.02, 0.04)   ## meia-extensão da caixa de onde as chamas nascem
@export var velocidade_chamas: Vector2 = Vector2(0.22, 0.45)     ## min/max

var _particulas: CPUParticles3D
var _luz: OmniLight3D
var _t := 0.0


func _ready() -> void:
	_posicionar()
	_criar()
	_aplicar_intensidade()


func _posicionar() -> void:
	var anexo := get_parent() as BoneAttachment3D
	if anexo == null:
		return
	var sk := anexo.get_skeleton() if anexo.has_method(&"get_skeleton") else null
	if sk == null:
		sk = anexo.get_parent() as Skeleton3D
	if sk == null:
		return
	var i := sk.find_bone(anexo.bone_name)
	if i < 0:
		return
	transform = sk.get_bone_global_rest(i).affine_inverse() * Transform3D(Basis(), posicao_repouso)


func _criar() -> void:
	for c in get_children():
		if c.owner == null:   # criados por código (não salvos na cena)
			c.queue_free()
	_particulas = CPUParticles3D.new()
	_particulas.name = "Chamas"
	var quad := QuadMesh.new()
	quad.size = Vector2(tamanho_particula, tamanho_particula)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	_particulas.mesh = quad
	_particulas.amount = quantidade
	_particulas.lifetime = vida_particula
	_particulas.local_coords = true          # ficam dentro da boca mesmo andando
	_particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas.emission_box_extents = caixa_emissao
	_particulas.direction = Vector3(0, 1, 0.15)
	_particulas.spread = 18.0
	_particulas.initial_velocity_min = velocidade_chamas.x
	_particulas.initial_velocity_max = velocidade_chamas.y
	_particulas.gravity = Vector3(0, 0.35, 0)   # sobe
	_particulas.damping_min = 0.3
	_particulas.damping_max = 0.6
	_particulas.scale_amount_min = 0.8
	_particulas.scale_amount_max = 1.4
	var encolher := Curve.new()
	encolher.add_point(Vector2(0.0, 1.0))
	encolher.add_point(Vector2(1.0, 0.25))
	_particulas.scale_amount_curve = encolher
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	rampa.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.6, 0.12, 0.95),
			Color(0.85, 0.18, 0.04, 0.7), Color(0.25, 0.04, 0.02, 0.0)])
	_particulas.color_ramp = rampa
	add_child(_particulas)
	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.position = posicao_luz
	_luz.light_color = cor_luz
	_luz.omni_range = alcance_luz
	_luz.shadow_enabled = false
	add_child(_luz)


func _aplicar_intensidade() -> void:
	if _particulas:
		_particulas.emitting = intensidade > 0.0
		_particulas.speed_scale = clampf(0.7 + 0.3 * intensidade, 0.5, 2.0)
		_particulas.scale_amount_min = 0.8 * maxf(intensidade, 0.3)
		_particulas.scale_amount_max = 1.4 * maxf(intensidade, 0.3)
	if _luz:
		_luz.visible = intensidade > 0.0


func _process(delta: float) -> void:
	if _luz == null:
		return
	_t += delta
	# tremor: soma de senos em frequências diferentes (sem padrão visível) + um pouco de ruído
	var tremor := 0.5 * sin(_t * 13.0) + 0.3 * sin(_t * 23.7 + 1.3) + 0.2 * sin(_t * 41.1 + 0.4)
	tremor += randf_range(-0.15, 0.15)
	_luz.light_energy = energia_luz * intensidade * (1.0 + tremor_luz * tremor)
