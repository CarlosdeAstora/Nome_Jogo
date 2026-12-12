# magia_pentagramas.gd — ataque mágico do Clérigo Sombrio. Nó filho da raiz do inimigo, chamado pelas faixas de
# método do clipe golpes/magia (gerar_golpes.gd):
#   brilhar_cajado()  o pentagrama da cabeça do cajado acende (cajado erguido);
#   invocar()         na batida do cajado no chão, surgem `quantidade` pentagramas flutuando em volta dele.
# Cada pentagrama cospe uma bola de fogo (BolaFogo) no Player, um de cada vez, a cada `intervalo` s, e some.
# Os pentagramas acompanham o Clérigo (ele pode voltar a andar/atacar enquanto disparam).
class_name MagiaPentagramas
extends Node3D

@export var caminho_cajado: NodePath = ^"../Modelo/Clerigo_Rig/GeneralSkeleton/MaoEsquerda/Cajado"
## Centro do pentagrama da cabeça do cajado, no espaço do Cajado (origem na pega).
@export var centro_cajado: Vector3 = Vector3(0, 0.87, 0)
@export var raio_cajado: float = 0.17
@export var cor: Color = Color(1.0, 0.22, 0.08, 1.0)

@export_group("Pentagramas")
## Posições dos pentagramas no espaço do Clérigo (frente = −Z), na ordem em que disparam.
@export var posicoes: Array[Vector3] = [Vector3(-1.7, 2.6, 0.2), Vector3(0, 3.5, 0.8), Vector3(1.7, 2.6, 0.2)]
@export var raio_pentagrama: float = 0.45
## Tempo (s) da invocação até o 1º disparo, e entre um disparo e o próximo.
@export var primeiro_disparo: float = 1.2
@export var intervalo: float = 2.0
@export var tempo_surgir: float = 0.4

@export_group("Bola de fogo")
## Dano de cada bola. Se o ataque atual do Clérigo (AtaqueInimigo) tiver dano, usa o dele.
@export var dano: int = 25
@export var velocidade: float = 10.0
## Altura (m) do ponto do Player em que a bola mira (o peito).
@export var altura_mira: float = 1.1

var _inimigo: Node3D
var _brilho: MeshInstance3D
var _luz_brilho: OmniLight3D
var _brilhando := false
var _tween_brilho: Tween
var _pentagramas: Array[Node3D] = []


func _ready() -> void:
	_inimigo = get_parent() as Node3D
	_criar_brilho_cajado()


func _process(delta: float) -> void:
	# Clipe interrompido antes da batida (atordoado, crítico, morte...): o cajado apaga.
	if _brilhando and _inimigo.get(&"_golpe_atual") == -1:
		_apagar_cajado()
	var alvo := _alvo()
	for p in _pentagramas:
		if not is_instance_valid(p):
			continue
		var giro: Node3D = p.get_child(0)
		giro.rotate_z(delta * 0.8)
		if alvo:
			var mira := alvo.global_position + Vector3.UP * altura_mira
			if p.global_position.distance_to(mira) > 0.1:
				p.look_at(mira)


# --- Faixas de método do clipe -------------------------------------------------------------------------------

func brilhar_cajado() -> void:
	if _brilho == null:
		return
	_brilhando = true
	_animar_brilho(1.0, 0.3)
	# #insira aqui o arquivo de áudio (zumbido do cajado acendendo)


func invocar() -> void:
	var valor := dano
	var ataque = _inimigo.get(&"_ataque_atual")
	if ataque is AtaqueInimigo and ataque.dano > 0.0:
		valor = int(ataque.dano)
	_brilhando = false
	_animar_brilho(0.0, 0.8)
	for i in posicoes.size():
		var p := _criar_pentagrama(posicoes[i])
		_pentagramas.append(p)
		_sequencia(p, primeiro_disparo + intervalo * i, valor)
	# #insira aqui o arquivo de áudio (pentagramas surgindo)


# --- Cajado ----------------------------------------------------------------------------------------------------

func _criar_brilho_cajado() -> void:
	var cajado := get_node_or_null(caminho_cajado) as Node3D
	if cajado == null:
		return
	_brilho = MeshInstance3D.new()
	_brilho.mesh = Pentagrama.malha(raio_cajado, 0.03)
	_brilho.material_override = Pentagrama.material(Color(cor, 0.0))
	_brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cajado.add_child(_brilho)
	_brilho.position = centro_cajado
	# o plano do aro: o eixo de menor extensão dos vértices da cabeça é a normal
	var normal := _normal_do_aro(cajado)
	if absf(normal.dot(Vector3.UP)) < 0.99:
		_brilho.basis = Basis.looking_at(-normal, Vector3.UP)
	_brilho.scale = Vector3.ONE * 1.08   # um pouco maior que o aro, para não sumir dentro dele
	_luz_brilho = OmniLight3D.new()
	_luz_brilho.light_color = cor
	_luz_brilho.light_energy = 0.0
	_luz_brilho.omni_range = 5.0
	cajado.add_child(_luz_brilho)
	_luz_brilho.position = centro_cajado


func _normal_do_aro(cajado: Node3D) -> Vector3:
	for filho in cajado.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (filho as MeshInstance3D).mesh
		if m == null:
			continue
		var minimo := Vector3.INF
		var maximo := -Vector3.INF
		var xf := cajado.global_transform.affine_inverse() * (filho as Node3D).global_transform
		for s in m.get_surface_count():
			for v in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var w: Vector3 = xf * v
				if absf(w.y - centro_cajado.y) < raio_cajado * 0.9:
					minimo = minimo.min(w)
					maximo = maximo.max(w)
		var ext := maximo - minimo
		return Vector3(0, 0, 1) if ext.z < ext.x else Vector3(1, 0, 0)
	return Vector3(0, 0, 1)


func _animar_brilho(alvo: float, duracao: float) -> void:
	if _tween_brilho:
		_tween_brilho.kill()
	_tween_brilho = create_tween().set_parallel()
	_tween_brilho.tween_property(_brilho.material_override, ^"albedo_color:a", alvo, duracao)
	_tween_brilho.tween_property(_luz_brilho, ^"light_energy", alvo * 3.0, duracao)


func _apagar_cajado() -> void:
	_brilhando = false
	_animar_brilho(0.0, 0.3)


# --- Pentagramas flutuantes -------------------------------------------------------------------------------------

func _criar_pentagrama(posicao: Vector3) -> Node3D:
	var p := Node3D.new()
	add_child(p)
	p.position = posicao   # o nó fica na raiz do inimigo, sem escala/rotação: espaço do Clérigo
	var giro := MeshInstance3D.new()
	giro.mesh = Pentagrama.malha(raio_pentagrama, 0.05)
	giro.material_override = Pentagrama.material(Color(cor, 0.9))
	giro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(giro)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 1.5
	luz.omni_range = 4.0
	p.add_child(luz)
	p.scale = Vector3.ONE * 0.01
	var t := p.create_tween()
	t.tween_property(p, ^"scale", Vector3.ONE, tempo_surgir).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return p


## Espera, pisca mais forte, cospe a bola de fogo no Player e some.
func _sequencia(p: Node3D, espera: float, valor: int) -> void:
	var giro: MeshInstance3D = p.get_child(0)
	var luz: OmniLight3D = p.get_child(1)
	var mat: StandardMaterial3D = giro.material_override
	var t := p.create_tween()   # do próprio pentagrama: some junto se o Clérigo morrer
	t.tween_interval(maxf(espera - 0.35, 0.0))
	t.tween_property(luz, ^"light_energy", 5.0, 0.35)
	t.parallel().tween_property(p, ^"scale", Vector3.ONE * 1.25, 0.35)
	t.tween_callback(_disparar.bind(p, valor))
	t.tween_property(luz, ^"light_energy", 0.0, 0.4)
	t.parallel().tween_property(mat, ^"albedo_color:a", 0.0, 0.4)
	t.parallel().tween_property(p, ^"scale", Vector3.ONE * 0.2, 0.4)
	t.tween_callback(_remover.bind(p))


func _disparar(p: Node3D, valor: int) -> void:
	var alvo := _alvo()
	if alvo == null:
		return
	var mira := alvo.global_position + Vector3.UP * altura_mira
	var origem := p.global_position + (mira - p.global_position).normalized() * 0.2
	BolaFogo.lancar(self, origem, mira, valor, velocidade, _inimigo)


func _remover(p: Node3D) -> void:
	_pentagramas.erase(p)
	p.queue_free()


func _alvo() -> Node3D:
	var alvo = _inimigo.get(&"target")
	if alvo is Node3D and is_instance_valid(alvo):
		return alvo
	return get_tree().get_first_node_in_group(&"player") as Node3D
