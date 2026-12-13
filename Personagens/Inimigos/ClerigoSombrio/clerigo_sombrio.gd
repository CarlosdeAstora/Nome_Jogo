# clerigo_sombrio.gd — Clérigo Sombrio (chefe). Herda o Inimigo e acrescenta o TELEPORTE (13/12/2026, pedido do
# Carlos): bate o cajado no chão, pisca e some; reaparece LONGE (e conjura os pentagramas na hora) ou PERTO do Player
# (e começa o combo de espada na hora). Tudo pelas faixas de método do clipe `golpes/teleporte` (gerar_golpes.gd):
#   teleporte_batida()    cajado no chão: poeira/faíscas no pé do cajado e o som do teleporte (pico ~0,5–0,8 s depois);
#   teleporte_piscar()    começa a piscar (o modelo some e volta, cada vez mais rápido, com brilho vermelho);
#   teleporte_sumir()     estouro de partículas, some (hurtbox desligada) e vai para o destino;
#   teleporte_aparecer()  estouro no destino, aparece e solta o próximo ataque (pentagramas ou combo).
class_name ClerigoSombrio
extends Inimigo

@export_group("Teleporte")
## Distância do Player ao reaparecer perto (o combo começa na hora; o attack_radius é 2,0).
@export var teleporte_perto: float = 1.8
## Distância do Player ao reaparecer longe (dentro do alcance dos pentagramas, 3–16 m).
@export var teleporte_longe: float = 10.0
## Chance de ir para longe (só se os pentagramas estiverem fora do cooldown), com o Player perto / longe dele.
@export_range(0.0, 1.0) var chance_longe_perto: float = 0.6
@export_range(0.0, 1.0) var chance_longe_longe: float = 0.3
## O destino nunca fica a mais disto do spawn (a arena: cerca a ±31 m em X e o spawn a ~28 m da cerca da frente).
@export var raio_teleporte: float = 15.0
## Abaixo desta distância o Player conta como "perto" para a chance acima.
@export var distancia_perto: float = 6.0
@export var som_teleporte: AudioStream = preload("res://Audio/SFX/teleporte_clerigo.mp3")
@export var volume_teleporte_db: float = 0.0
@export var cor_teleporte: Color = Color(1.0, 0.22, 0.08, 1.0)   # a mesma dos pentagramas

const NOME_TELEPORTE := &"teleporte"
const NOME_MAGIA := &"pentagramas"
const NOME_COMBO := &"combo_cavaleiro"

var _piscando := false
var _sumido := false
var _pisca_tempo := 0.0
var _pisca_proximo := 0.0
var _destino := Vector3.ZERO
var _vai_longe := false
var _brilho_pisca: StandardMaterial3D


func _process(delta: float) -> void:
	# Teleporte interrompido (atordoado, morte...) no meio: volta a aparecer, inteiro.
	if (_piscando or _sumido) and (_golpe_atual < 0 or _ataque_atual == null or _ataque_atual.nome != NOME_TELEPORTE):
		_restaurar_visual()
		return
	if _piscando:
		_pisca_tempo += delta
		_pisca_proximo -= delta
		if _pisca_proximo <= 0.0:
			var modelo := get_node_or_null(^"Modelo") as Node3D
			if modelo:
				modelo.visible = not modelo.visible
			# cada vez mais rápido: 0,12 s → 0,04 s
			_pisca_proximo = lerpf(0.12, 0.04, clampf(_pisca_tempo / 0.45, 0.0, 1.0))


## Teleporte só entra no sorteio se houver para onde ir (o alvo existe).
func _disponivel(i: int, distancia: float) -> bool:
	if not super._disponivel(i, distancia):
		return false
	if ataques[i].nome == NOME_TELEPORTE:
		# só dentro da área dele (com o Player longe do spawn, p.ex. depois de morrer, ele atravessava o mapa)
		return is_instance_valid(target) and target.global_position.distance_to(_spawn_position) < leash_range * 0.9
	return true


# --- Faixas de método --------------------------------------------------------------------------------------------

func teleporte_batida() -> void:
	if not _no_teleporte():
		return
	var cajado := get_node_or_null(^"Modelo/Clerigo_Rig/GeneralSkeleton/MaoEsquerda/Cajado") as Node3D
	var pe := global_position
	if cajado:
		pe = Vector3(cajado.global_position.x, global_position.y + 0.05, cajado.global_position.z)
	Faiscas.emitir(self, pe, Vector3.UP, _preset_batida())
	if som_teleporte:
		SomEfeito.tocar(self, global_position + Vector3.UP * 1.5, som_teleporte, volume_teleporte_db)


func teleporte_piscar() -> void:
	if not _no_teleporte():
		return
	_piscando = true
	_pisca_tempo = 0.0
	_pisca_proximo = 0.0
	if _brilho_pisca == null:
		_brilho_pisca = StandardMaterial3D.new()
		_brilho_pisca.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_brilho_pisca.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_brilho_pisca.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_brilho_pisca.albedo_color = Color(cor_teleporte, 0.55)
	for m in _malhas():
		m.material_overlay = _brilho_pisca


func teleporte_sumir() -> void:
	if not _no_teleporte():
		return
	_piscando = false
	_sumido = true
	_estouro(global_position)
	var modelo := get_node_or_null(^"Modelo") as Node3D
	if modelo:
		modelo.visible = false
	var hurtbox := get_node_or_null(^"Hurtbox")
	if hurtbox:
		hurtbox.ativa = false
	_escolher_destino()
	global_position = _destino
	velocity = Vector3.ZERO
	if is_instance_valid(target):
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))


func teleporte_aparecer() -> void:
	if not _no_teleporte():
		return
	_restaurar_visual()
	_estouro(global_position)
	if not is_instance_valid(target):
		return
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
	# perto, mas o destino foi puxado para dentro da arena e o Player ficou fora do alcance: só reaparece
	if not _vai_longe and global_position.distance_to(target.global_position) > attack_radius * 1.5:
		return
	var i := _indice(NOME_MAGIA if _vai_longe else NOME_COMBO)
	if i >= 0:
		_garantir_cooldowns()
		_iniciar_ataque(i)   # na hora, sem o intervalo entre ataques


# --- Destino -------------------------------------------------------------------------------------------------------

func _escolher_destino() -> void:
	var alvo := target.global_position
	var distancia := global_position.distance_to(alvo)
	var magia := _indice(NOME_MAGIA)
	_garantir_cooldowns()
	var magia_pronta := magia >= 0 and _cooldown_ataques[magia] <= 0.0
	var chance := chance_longe_perto if distancia < distancia_perto else chance_longe_longe
	_vai_longe = magia_pronta and randf() < chance
	# direção do Player para onde o clérigo está (longe: para trás desse lado; perto: até 100° para os lados)
	var de_lado := global_position - alvo
	de_lado.y = 0.0
	if de_lado.length() < 0.1:
		de_lado = Vector3.FORWARD
	de_lado = de_lado.normalized()
	var abertura := deg_to_rad(70.0 if _vai_longe else 100.0)
	var dir := de_lado.rotated(Vector3.UP, randf_range(-abertura, abertura))
	var ponto := alvo + dir * (teleporte_longe if _vai_longe else teleporte_perto)
	# não sai da área dele (leash): puxa o ponto para dentro, na direção do spawn
	var do_spawn := ponto - _spawn_position
	do_spawn.y = 0.0
	var limite := minf(raio_teleporte, leash_range * 0.8)
	if do_spawn.length() > limite:
		ponto = _spawn_position + do_spawn.normalized() * limite + Vector3.UP * (ponto.y - _spawn_position.y)
	# no chão navegável mais perto (não aparece dentro de parede nem fora da arena)
	var mapa := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(mapa) > 0:
		ponto = NavigationServer3D.map_get_closest_point(mapa, ponto)
	_destino = ponto


func _indice(nome: StringName) -> int:
	for i in ataques.size():
		if ataques[i] and ataques[i].nome == nome:
			return i
	return -1


func _no_teleporte() -> bool:
	return _golpe_atual >= 0 and _ataque_atual != null and _ataque_atual.nome == NOME_TELEPORTE


func _restaurar_visual() -> void:
	_piscando = false
	_sumido = false
	var modelo := get_node_or_null(^"Modelo") as Node3D
	if modelo:
		modelo.visible = true
	var hurtbox := get_node_or_null(^"Hurtbox")
	if hurtbox:
		hurtbox.ativa = true
	for m in _malhas():
		if m.material_overlay == _brilho_pisca:
			m.material_overlay = null


# --- Efeitos -------------------------------------------------------------------------------------------------------

## Coluna de fagulhas vermelhas subindo (três estouros ao longo da altura dele) + clarão.
func _estouro(pos: Vector3) -> void:
	for h in [0.3, 1.4, 2.5]:
		Faiscas.emitir(self, pos + Vector3.UP * h, Vector3.UP, _preset_estouro())


func _preset_estouro() -> Dictionary:
	return {
		"quantidade": 36, "duracao": 0.7, "velocidade": Vector2(1.0, 3.5), "abertura": 120.0,
		"gravidade": -3.0, "tamanho": 0.1, "clarao": 0.0, "amortecimento": Vector2(1.5, 4.0),
		"cores": [Color(1.0, 0.85, 0.6, 1), cor_teleporte, Color(cor_teleporte.darkened(0.6), 0)],
		"luz_cor": cor_teleporte, "luz_energia": 5.0, "luz_alcance": 6.0, "luz_duracao": 0.25,
	}


func _preset_batida() -> Dictionary:
	return {
		"quantidade": 30, "duracao": 0.6, "velocidade": Vector2(1.5, 3.5), "abertura": 160.0,
		"gravidade": 6.0, "tamanho": 0.08, "clarao": 0.0, "amortecimento": Vector2(1.0, 3.0),
		"cores": [Color(1.0, 0.7, 0.4, 1), Color(0.55, 0.45, 0.4, 1), Color(0.3, 0.27, 0.25, 0)],
		"luz_cor": cor_teleporte, "luz_energia": 3.0, "luz_alcance": 4.0, "luz_duracao": 0.12,
	}
