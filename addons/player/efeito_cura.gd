# efeito_cura.gd — efeito sagrado do Milagre de Cura, tudo por código (estilo PS1: poucas partículas quadradas, sem luz).
# Durante a conjuração: círculo dourado aos pés acendendo, partículas de luz subindo e uma luz que cresce.
# Na cura: coluna de luz que sobe e se fecha, estouro de partículas e um clarão. Interrompido (flinch): apaga rápido.
# Uso: var e := EfeitoCura.iniciar(player, duracao); ... e.concluir()  /  e.cancelar()
class_name EfeitoCura
extends Node3D

const COR := Color(1.0, 0.88, 0.55)
const RAIO := 0.9

var _duracao := 2.5
var _anel: MeshInstance3D
var _mat_anel: StandardMaterial3D
var _subindo: CPUParticles3D
var _luz: OmniLight3D
var _terminando := false


static func iniciar(player: Node3D, duracao: float) -> EfeitoCura:
	var e := EfeitoCura.new()
	e._duracao = duracao
	player.add_child(e)   # o corpo do Player não gira (só o modelo): o círculo fica deitado aos pés
	return e


func _ready() -> void:
	_anel = MeshInstance3D.new()
	_anel.mesh = _malha_anel()
	_mat_anel = _material(Color(COR, 0.0))
	_anel.material_override = _mat_anel
	_anel.position.y = 0.12   # acima das pedras do chão (a 0,04 o terreno cobria partes do aro)
	add_child(_anel)

	_subindo = _particulas(26, 1.3, Vector2(0.4, 1.1), 0.06)
	_subindo.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_subindo.emission_ring_axis = Vector3.UP
	_subindo.emission_ring_radius = RAIO * 0.9
	_subindo.emission_ring_inner_radius = RAIO * 0.3
	_subindo.emission_ring_height = 0.05
	_subindo.gravity = Vector3.UP * 0.4
	_subindo.spread = 10.0
	add_child(_subindo)
	_subindo.emitting = true

	_luz = OmniLight3D.new()
	_luz.light_color = COR
	_luz.light_energy = 0.0
	_luz.omni_range = 4.0
	_luz.position.y = 1.0
	add_child(_luz)

	var t := create_tween().set_parallel()
	t.tween_property(_mat_anel, ^"albedo_color:a", 0.9, minf(0.6, _duracao))
	t.tween_property(_luz, ^"light_energy", 2.0, _duracao)


func _process(delta: float) -> void:
	_anel.rotate_y(delta * 0.6)


## A cura saiu: coluna de luz, estouro e clarão; depois some sozinho.
func concluir() -> void:
	if _terminando:
		return
	_terminando = true
	_subindo.emitting = false
	# coluna de luz: cilindro aditivo que some de cima para baixo e se fecha
	var coluna := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = RAIO * 0.75
	cil.bottom_radius = RAIO * 0.75
	cil.height = 6.0
	cil.radial_segments = 10
	cil.rings = 1
	cil.cap_top = false
	cil.cap_bottom = false
	coluna.mesh = cil
	var mat_col := ShaderMaterial.new()
	mat_col.shader = _shader_coluna()
	mat_col.set_shader_parameter(&"cor", Color(COR, 0.75))
	coluna.material_override = mat_col
	coluna.position.y = 3.0
	add_child(coluna)
	var estouro := _particulas(40, 0.9, Vector2(2.0, 4.5), 0.08)
	estouro.one_shot = true
	estouro.explosiveness = 0.9
	estouro.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	estouro.emission_sphere_radius = 0.5
	estouro.position.y = 0.8
	estouro.spread = 35.0
	estouro.gravity = Vector3.DOWN * 1.0
	add_child(estouro)
	estouro.emitting = true
	var t := create_tween().set_parallel()
	t.tween_property(_luz, ^"light_energy", 6.0, 0.08)
	t.tween_property(_luz, ^"light_energy", 0.0, 0.9).set_delay(0.08)
	t.tween_property(coluna, ^"scale", Vector3(0.15, 1.0, 0.15), 0.8).set_ease(Tween.EASE_IN)
	t.tween_method(func(a: float): mat_col.set_shader_parameter(&"cor", Color(COR, a)), 0.75, 0.0, 0.8)
	t.tween_property(_mat_anel, ^"albedo_color:a", 0.0, 0.9)
	t.chain().tween_interval(0.6)
	t.chain().tween_callback(queue_free)
	# #insira aqui o arquivo de áudio (coro/sino da cura)


## Conjuração interrompida: apaga em 0,3 s.
func cancelar() -> void:
	if _terminando:
		return
	_terminando = true
	_subindo.emitting = false
	var t := create_tween().set_parallel()
	t.tween_property(_mat_anel, ^"albedo_color:a", 0.0, 0.3)
	t.tween_property(_luz, ^"light_energy", 0.0, 0.3)
	t.chain().tween_interval(1.0)
	t.chain().tween_callback(queue_free)


static var _shader_col: Shader


## Coluna aditiva que some para cima (alfa pela altura local do cilindro, −3..3 m).
static func _shader_coluna() -> Shader:
	if _shader_col == null:
		_shader_col = Shader.new()
		_shader_col.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 cor : source_color;
varying float h;
void vertex() { h = VERTEX.y; }
void fragment() {
	ALBEDO = cor.rgb;
	ALPHA = cor.a * (1.0 - smoothstep(-2.6, 3.0, h)) * smoothstep(-3.0, -2.8, h);
}"""
	return _shader_col


func _material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = cor
	return m


func _particulas(qtd: int, vida: float, vel: Vector2, tamanho: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = qtd
	p.lifetime = vida
	p.lifetime_randomness = 0.4
	p.local_coords = false
	p.emitting = false
	p.direction = Vector3.UP
	p.initial_velocity_min = vel.x
	p.initial_velocity_max = vel.y
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 0.9, 1), Color(1.0, 0.8, 0.35, 1), Color(1.0, 0.6, 0.2, 0)])
	p.color_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2(tamanho, tamanho)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = m
	p.mesh = quad
	return p


## Anel duplo no chão (plano XZ): aro externo grosso + aro interno fino + 4 raios curtos em cruz.
func _malha_anel() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_aro(st, RAIO - 0.06, RAIO, 32)
	_aro(st, RAIO * 0.72 - 0.02, RAIO * 0.72, 32)
	for i in 4:
		var d := Vector3(cos(TAU * i / 4), 0, sin(TAU * i / 4))
		var lado := d.cross(Vector3.UP) * 0.025
		var a := d * RAIO * 0.72
		var b := d * RAIO * 1.15
		for v in [a - lado, b - lado, b + lado, a - lado, b + lado, a + lado]:
			st.add_vertex(v)
	return st.commit()


func _aro(st: SurfaceTool, r0: float, r1: float, n: int) -> void:
	for i in n:
		var d0 := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
		var d1 := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
		for v in [d0 * r0, d0 * r1, d1 * r1, d0 * r0, d1 * r1, d1 * r0]:
			st.add_vertex(v)
