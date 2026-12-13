# bencao_baphomet.gd — buff que o Cultista de Baphomet põe em OUTRO inimigo: +bonus_dano no dano causado e
# −reducao no dano recebido (multiplicadores do Inimigo). Acaba em `duracao` s ou quando o conjurador morre (ou
# sai da cena). Abençoar de novo o mesmo alvo renova o tempo. Visual: pentagrama invertido girando aos pés do alvo,
# fagulhas roxas subindo e luz. Tudo por código; fica como filho do inimigo abençoado (some junto se ele morrer).
# Uso: BencaoBaphomet.aplicar(alvo, conjurador, duracao, bonus_dano, reducao)
class_name BencaoBaphomet
extends Node3D

const COR := Color(0.85, 0.12, 0.45)

var duracao := 20.0
var bonus_dano := 0.25
var reducao := 0.25
var conjurador: Node
var _restante := 0.0
var _alvo: Node
var _aplicado := false
var _simbolo: MeshInstance3D
var _luz: OmniLight3D
var _particulas: CPUParticles3D
var _saindo := false
## Olhos brilhando do abençoado: dois pontos presos ao osso Head, `OLHOS_DESLOCAMENTO` à frente/acima dele (espaço
## do corpo: x = lado, y = cima, z = frente é −Z). Aproximado para os humanoides do jogo.
const OLHOS_DESLOCAMENTO := Vector3(0.045, 0.09, -0.13)
const COR_OLHOS := Color(1.0, 0.25, 0.6)
var _cabeca: BoneAttachment3D
var _olhos: Array[MeshInstance3D] = []


static func aplicar(alvo: Node, quem: Node, tempo: float, bonus: float, red: float) -> BencaoBaphomet:
	for filho in alvo.get_children():
		if filho is BencaoBaphomet and not filho._saindo:
			filho._trocar_conjurador(quem)
			filho._restante = tempo
			filho._clarao()
			return filho
	var b := BencaoBaphomet.new()
	b.name = "BencaoBaphomet"
	b.duracao = tempo
	b.bonus_dano = bonus
	b.reducao = red
	alvo.add_child(b)
	b._trocar_conjurador(quem)
	return b


func _ready() -> void:
	_alvo = get_parent()
	_restante = duracao
	if &"multiplicador_dano_causado" in _alvo:
		_alvo.multiplicador_dano_causado *= 1.0 + bonus_dano
		_alvo.multiplicador_dano_recebido *= 1.0 - reducao
		_aplicado = true
	_montar_visual()
	_clarao()
	print("%s abençoado por Baphomet (%.0f s)" % [_alvo.name, duracao])
	# #insira aqui o arquivo de áudio (bênção: coro grave / sino)


func _exit_tree() -> void:
	_desfazer()
	_exit_tree_olhos()


func _process(delta: float) -> void:
	if _saindo:
		return
	_restante -= delta
	if _simbolo:
		_simbolo.rotate_y(delta * 1.2)
	_posicionar_olhos()
	# conjurador morto (já no clipe de morte, antes de sumir) também encerra
	if _restante <= 0.0 or not is_instance_valid(conjurador) \
			or (conjurador is Inimigo and conjurador.current_state == Inimigo.State.MORTO):
		encerrar()


## Tira o buff (fim do tempo ou morte do conjurador): os multiplicadores voltam na hora; o visual apaga em 0,4 s.
func encerrar() -> void:
	if _saindo:
		return
	_saindo = true
	_desfazer()
	_particulas.emitting = false
	var t := create_tween().set_parallel()
	t.tween_property(_luz, ^"light_energy", 0.0, 0.4)
	t.tween_property(_simbolo.material_override, ^"albedo_color:a", 0.0, 0.4)
	for o in _olhos:
		t.tween_property(o.material_override, ^"albedo_color:a", 0.0, 0.4)
	t.chain().tween_callback(queue_free)


func _exit_tree_olhos() -> void:
	if is_instance_valid(_cabeca):
		_cabeca.queue_free()


func _desfazer() -> void:
	if not _aplicado or not is_instance_valid(_alvo):
		return
	_aplicado = false
	_alvo.multiplicador_dano_causado /= 1.0 + bonus_dano
	_alvo.multiplicador_dano_recebido /= 1.0 - reducao


func _trocar_conjurador(quem: Node) -> void:
	conjurador = quem


func _montar_visual() -> void:
	_simbolo = MeshInstance3D.new()
	_simbolo.mesh = Pentagrama.malha(0.75, 0.05)
	_simbolo.material_override = Pentagrama.material(Color(COR, 0.85))
	_simbolo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_simbolo)
	# deitado no chão (plano XY → XZ) e invertido (ponta para trás de quem olha de frente)
	_simbolo.basis = Basis(Vector3.RIGHT, -PI / 2) * Basis(Vector3.BACK, PI)
	_simbolo.position = Vector3.UP * 0.05
	_luz = OmniLight3D.new()
	_luz.light_color = COR
	_luz.light_energy = 1.6
	_luz.omni_range = 4.0
	_luz.position = Vector3.UP * 1.0
	add_child(_luz)
	_particulas = CPUParticles3D.new()
	_particulas.amount = 24
	_particulas.lifetime = 1.2
	_particulas.local_coords = false
	_particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_particulas.emission_ring_axis = Vector3.UP
	_particulas.emission_ring_radius = 0.6
	_particulas.emission_ring_inner_radius = 0.4
	_particulas.emission_ring_height = 0.05
	_particulas.direction = Vector3.UP
	_particulas.spread = 10.0
	_particulas.gravity = Vector3.ZERO
	_particulas.initial_velocity_min = 0.6
	_particulas.initial_velocity_max = 1.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.6, 0.8, 1), COR, Color(COR, 0.0)])
	_particulas.color_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	quad.material = m
	_particulas.mesh = quad
	add_child(_particulas)
	_criar_olhos()


func _criar_olhos() -> void:
	var sk := _alvo.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty():
		return
	var esqueleto := sk[0] as Skeleton3D
	if esqueleto.find_bone("Head") < 0:
		return
	_cabeca = BoneAttachment3D.new()
	_cabeca.bone_name = "Head"
	esqueleto.add_child(_cabeca)
	for i in 2:
		var o := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.06, 0.06)
		o.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = COR_OLHOS
		m.albedo_texture = _textura_brilho()
		o.material_override = m
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cabeca.add_child(o)
		_olhos.append(o)
	var luz := OmniLight3D.new()
	luz.light_color = COR_OLHOS
	luz.light_energy = 0.8
	luz.omni_range = 1.2
	_cabeca.add_child(luz)
	_olhos_luz = luz


var _olhos_luz: OmniLight3D


## Põe os olhos à frente do osso da cabeça, na orientação do corpo (o osso importado tem eixos próprios).
func _posicionar_olhos() -> void:
	if not is_instance_valid(_cabeca) or _olhos.is_empty():
		return
	var corpo := (_alvo as Node3D).global_basis.orthonormalized()
	var base := _cabeca.global_position
	for i in 2:
		var d := OLHOS_DESLOCAMENTO
		d.x *= -1.0 if i == 0 else 1.0
		_olhos[i].global_position = base + corpo * d
	_olhos_luz.global_position = base + corpo * Vector3(0, OLHOS_DESLOCAMENTO.y, OLHOS_DESLOCAMENTO.z - 0.1)


static var _tex_brilho: GradientTexture2D

## Ponto redondo que some nas bordas.
static func _textura_brilho() -> GradientTexture2D:
	if _tex_brilho == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		_tex_brilho = GradientTexture2D.new()
		_tex_brilho.gradient = g
		_tex_brilho.fill = GradientTexture2D.FILL_RADIAL
		_tex_brilho.fill_from = Vector2(0.5, 0.5)
		_tex_brilho.fill_to = Vector2(1.0, 0.5)
		_tex_brilho.width = 32
		_tex_brilho.height = 32
	return _tex_brilho


## Estouro de fagulhas ao abençoar/renovar.
func _clarao() -> void:
	if not is_inside_tree():
		return
	Faiscas.emitir(self, global_position + Vector3.UP * 1.2, Vector3.UP, {
		"quantidade": 36, "duracao": 0.8, "velocidade": Vector2(1.0, 3.0), "abertura": 180.0,
		"gravidade": 1.0, "tamanho": 0.07, "clarao": 0.0, "amortecimento": Vector2(1.5, 3.0),
		"cores": [Color(1.0, 0.7, 0.9, 1), COR, Color(0.3, 0.0, 0.15, 0)],
		"luz_cor": COR, "luz_energia": 4.0, "luz_alcance": 5.0, "luz_duracao": 0.3,
	})
