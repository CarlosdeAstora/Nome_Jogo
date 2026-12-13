class_name ChamasEspada
extends Node3D
## Chamas na lâmina da espada do Clérigo Sombrio (13/12/2026, pedido do Carlos: acesa a luta inteira, na cor do
## pentagrama das magias dele). Só visual: não muda dano nem regras. Tudo criado por código, no estilo do FogoVentre:
## quadradinhos aditivos sem luz (PS1) nascendo ao longo da lâmina + luz tremulando.
## Filho da `Espada` (lâmina ao longo do −Y local, da guarda ao fim em `lamina_inicio`..`lamina_fim`).
## As partículas ficam em coordenadas do MUNDO: ao golpear, a lâmina deixa um rastro de fogo.
## #insira aqui o arquivo de áudio (chama crepitando em loop / whoosh do golpe em chamas).

@export var cor: Color = Color(1.0, 0.22, 0.08)          ## mesma do `MagiaPentagramas.cor`
@export var lamina_inicio: float = -0.2                   ## Y local onde a lâmina começa (perto da guarda)
@export var lamina_fim: float = -1.35                     ## Y local da ponta
@export var quantidade: int = 90
@export var vida_particula: float = 0.45
@export var tamanho_particula: float = 0.06
@export var energia_luz: float = 1.4
@export var alcance_luz: float = 3.0
@export var tremor_luz: float = 0.3

var _particulas: CPUParticles3D
var _luz: OmniLight3D
var _t := 0.0


func _ready() -> void:
	var meio := (lamina_inicio + lamina_fim) * 0.5
	var meia := absf(lamina_fim - lamina_inicio) * 0.5
	_particulas = CPUParticles3D.new()
	_particulas.name = "Chamas"
	_particulas.position = Vector3(0.0, meio, 0.0)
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
	_particulas.local_coords = false            # rastro de fogo quando a espada se move
	_particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas.emission_box_extents = Vector3(0.03, meia, 0.02)
	_particulas.direction = Vector3(0, 1, 0)
	_particulas.spread = 30.0
	_particulas.initial_velocity_min = 0.05
	_particulas.initial_velocity_max = 0.2
	_particulas.gravity = Vector3(0, 0.9, 0)     # sobe no mundo, qualquer que seja a pose da espada
	_particulas.damping_min = 0.2
	_particulas.damping_max = 0.5
	_particulas.scale_amount_min = 0.8
	_particulas.scale_amount_max = 1.5
	var encolher := Curve.new()
	encolher.add_point(Vector2(0.0, 1.0))
	encolher.add_point(Vector2(1.0, 0.2))
	_particulas.scale_amount_curve = encolher
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
	rampa.colors = PackedColorArray([cor.lerp(Color(1, 0.85, 0.6), 0.6), Color(cor, 0.95),
			Color(cor.darkened(0.45), 0.7), Color(cor.darkened(0.8), 0.0)])
	_particulas.color_ramp = rampa
	add_child(_particulas)
	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.position = Vector3(0.0, meio, 0.0)
	_luz.light_color = cor
	_luz.omni_range = alcance_luz
	_luz.shadow_enabled = false
	add_child(_luz)


func _process(delta: float) -> void:
	_t += delta
	var tremor := 0.5 * sin(_t * 11.0) + 0.3 * sin(_t * 19.3 + 1.1) + 0.2 * sin(_t * 37.7 + 0.5)
	_luz.light_energy = energia_luz * (1.0 + tremor_luz * (tremor + randf_range(-0.15, 0.15)))
