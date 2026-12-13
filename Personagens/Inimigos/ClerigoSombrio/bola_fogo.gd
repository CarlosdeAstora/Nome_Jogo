# bola_fogo.gd — projétil da magia do Clérigo Sombrio. É uma Hitbox que voa em linha reta (sem perseguir):
# acerta a hurtbox do Player (dano, bloqueio ou deflect, como um golpe) e explode; com o Player invulnerável
# (i-frames do rolamento) passa direto. Explode também ao bater no cenário ou ao fim de `vida`.
# Uso: BolaFogo.lancar(no_qualquer, origem, ponto_alvo, dano, velocidade, dono)
class_name BolaFogo
extends Hitbox

const RAIO := 0.25
const SOM_DISPARO := "res://Audio/SFX/bola_fogo.mp3"   # "efeito bola de fogo" do Carlos (2,0 s)
const VOLUME_DISPARO_DB := 12.0
## Estouro ao acertar/bater (mesmo formato dos presets do Faiscas).
const ESTOURO := {
	"quantidade": 30, "duracao": 0.5, "velocidade": Vector2(1.5, 4.0), "abertura": 180.0,
	"gravidade": -1.5, "tamanho": 0.09, "clarao": 0.0, "amortecimento": Vector2(2.0, 5.0),
	"cores": [Color(1.0, 0.95, 0.6, 1), Color(1.0, 0.45, 0.08, 1), Color(0.45, 0.05, 0.02, 0)],
	"luz_cor": Color(1.0, 0.5, 0.15), "luz_energia": 5.0, "luz_alcance": 5.0, "luz_duracao": 0.15,
}

var direcao := Vector3.FORWARD
var velocidade := 10.0
var vida := 5.0
var _explodiu := false


static func lancar(referencia: Node, origem: Vector3, alvo: Vector3, valor: int, vel: float, quem: Node) -> BolaFogo:
	var b := BolaFogo.new()
	b.dono = quem
	if quem and &"multiplicador_dano_causado" in quem:   # buff do conjurador (ex.: bênção de Baphomet)
		valor = int(round(valor * quem.multiplicador_dano_causado))
	b.velocidade = vel
	var d := alvo - origem
	b.direcao = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	var raiz := referencia.get_tree().current_scene if referencia.get_tree().current_scene else referencia.get_tree().root
	raiz.add_child(b)
	b.global_position = origem
	b.ativar(valor)
	# som do disparo (do Carlos), no ponto de onde a bola sai; vale para toda bola (Clérigo e Cultista de Baphomet)
	var som := load(SOM_DISPARO) as AudioStream
	if som:
		SomEfeito.tocar(raiz, origem, som, VOLUME_DISPARO_DB)
	return b


func _ready() -> void:
	collision_layer = 0
	collision_mask = 4 | 1          # hurtbox do Player (camada 3) e cenário (camada 1)
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = RAIO
	forma.shape = esfera
	add_child(forma)
	_montar_visual()
	super._ready()
	body_entered.connect(_on_body_entered)


func _montar_visual() -> void:
	var nucleo := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.17
	esfera.height = 0.34
	esfera.radial_segments = 6
	esfera.rings = 3
	nucleo.mesh = esfera
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.75, 0.3)
	nucleo.material_override = mat
	nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nucleo)
	# chamas em volta + rastro (coordenadas do mundo: ficam para trás com o voo)
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.4
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3.UP * 1.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.14
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.9, 0.5, 1), Color(1.0, 0.35, 0.05, 1), Color(0.4, 0.05, 0.02, 0)])
	p.color_ramp = g
	var encolher := Curve.new()
	encolher.add_point(Vector2(0, 1))
	encolher.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = encolher
	var quad := QuadMesh.new()
	quad.size = Vector2(0.12, 0.12)
	var mq := StandardMaterial3D.new()
	mq.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mq.vertex_color_use_as_albedo = true
	mq.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mq.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = mq
	p.mesh = quad
	add_child(p)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.5, 0.15)
	luz.light_energy = 2.5
	luz.omni_range = 4.0
	add_child(luz)


func _physics_process(delta: float) -> void:
	if _explodiu:
		return
	global_position += direcao * velocidade * delta
	vida -= delta
	if vida <= 0.0:
		_explodir()


## Hurtbox do alvo: o golpe passa (dano/bloqueio/deflect) e a bola explode; com i-frames ela segue voando.
func _on_area_entered(area: Area3D) -> void:
	var hurtbox := area as Hurtbox
	if _explodiu or hurtbox == null or hurtbox.dono == dono:
		return
	if hurtbox.receber_golpe(dano, self):
		acertou.emit(hurtbox.dono)
		_explodir()


## Cenário: explode. Corpos de personagens são ignorados (o acerto é pela hurtbox).
func _on_body_entered(body: Node3D) -> void:
	if _explodiu or body is CharacterBody3D:
		return
	_explodir()


func _explodir() -> void:
	_explodiu = true
	set_deferred(&"monitoring", false)
	Faiscas.emitir(self, global_position, Vector3.UP, ESTOURO)
	# #insira aqui o arquivo de áudio (explosão da bola de fogo)
	queue_free()
