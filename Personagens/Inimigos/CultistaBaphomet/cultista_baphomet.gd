# cultista_baphomet.gd — Cultista de Baphomet (inimigo comum, conjurador). Herda o Inimigo e acrescenta as funções
# chamadas pelas faixas de método dos clipes (golpes_baphomet.tres, gerar_golpes.gd):
#   brilhar_cajado()  o pentagrama na ponta do cajado acende (bola de fogo e bênção);
#   lancar_bola()     uma bola de fogo (a mesma do Clérigo, BolaFogo) da ponta do cajado no peito do Player;
#   abencoar()        põe a bênção (BencaoBaphomet) num OUTRO inimigo aleatório por perto.
# A bênção só entra no sorteio se houver outro inimigo vivo a até `alcance_bencao` m (`_disponivel`).
class_name CultistaBaphomet
extends Inimigo

@export_group("Magias")
@export var caminho_cajado: NodePath = ^"Modelo/Baphomet_Rig/GeneralSkeleton/MaoEsquerda/Cajado"
## Ponta (gancho) do cajado, no espaço do Cajado (origem na pega): de onde sai a bola de fogo.
@export var ponta_cajado: Vector3 = Vector3(0, 0.66, -0.12)
@export var cor_magia: Color = Color(1.0, 0.22, 0.08, 1.0)
@export var velocidade_bola: float = 9.0
## Altura (m) do ponto do Player em que a bola mira (o peito).
@export var altura_mira: float = 1.1
@export var alcance_bencao: float = 20.0
@export var duracao_bencao: float = 20.0
@export_range(0.0, 1.0) var bonus_dano_bencao: float = 0.25
@export_range(0.0, 0.9) var reducao_dano_bencao: float = 0.25

var _brilho: MeshInstance3D
var _luz_brilho: OmniLight3D
var _brilhando := false
var _tween_brilho: Tween


func _ready() -> void:
	super._ready()
	_criar_brilho()


func _process(_delta: float) -> void:
	# Clipe interrompido (flinch, atordoado, morte...) antes de soltar a magia: o cajado apaga.
	if _brilhando and _golpe_atual == -1:
		_apagar()


## Bênção sem outro inimigo por perto não entra no sorteio.
func _disponivel(i: int, distancia: float) -> bool:
	if not super._disponivel(i, distancia):
		return false
	if ataques[i].nome == &"bencao":
		return not _candidatos_bencao().is_empty()
	return true


func _candidatos_bencao() -> Array:
	var livres := []
	var todos := []
	for n in get_tree().get_nodes_in_group(&"enemy"):
		if n == self or not is_instance_valid(n) or not (n is Inimigo) or n.is_queued_for_deletion():
			continue
		if n.health_component.get_Health() <= 0 or global_position.distance_to(n.global_position) > alcance_bencao:
			continue
		todos.append(n)
		if not n.get_children().any(func(c): return c is BencaoBaphomet):
			livres.append(n)
	return livres if not livres.is_empty() else todos   # prefere quem ainda não está abençoado


# --- Faixas de método --------------------------------------------------------------------------------------------

## `bencao` = true: brilho roxo da bênção; senão o laranja da bola de fogo.
func brilhar_cajado(bencao: bool = false) -> void:
	if _brilho == null or _golpe_atual < 0:
		return
	var cor: Color = BencaoBaphomet.COR if bencao else cor_magia
	(_brilho.material_override as StandardMaterial3D).albedo_color = Color(cor, 0.0)
	_luz_brilho.light_color = cor
	_brilhando = true
	_animar_brilho(1.0, 0.25)
	# #insira aqui o arquivo de áudio (cajado acendendo)


func lancar_bola() -> void:
	_apagar()
	if _golpe_atual < 0 or not is_instance_valid(target):
		return
	var cajado := get_node_or_null(caminho_cajado) as Node3D
	var origem := cajado.global_transform * ponta_cajado if cajado else global_position + Vector3.UP * 1.8
	var mira := target.global_position + Vector3.UP * altura_mira
	var dano := int(_ataque_atual.dano) if _ataque_atual else 20
	BolaFogo.lancar(self, origem, mira, dano, velocidade_bola, self)
	Faiscas.emitir(self, origem, (mira - origem).normalized(), BolaFogo.ESTOURO)


func abencoar() -> void:
	_apagar()
	if _golpe_atual < 0:
		return
	var candidatos := _candidatos_bencao()
	if candidatos.is_empty():
		return
	var alvo: Node3D = candidatos.pick_random()
	BencaoBaphomet.aplicar(alvo, self, duracao_bencao, bonus_dano_bencao, reducao_dano_bencao)


# --- Brilho do cajado ----------------------------------------------------------------------------------------------

func _criar_brilho() -> void:
	var cajado := get_node_or_null(caminho_cajado) as Node3D
	if cajado == null:
		return
	_brilho = MeshInstance3D.new()
	_brilho.mesh = Pentagrama.malha(0.13, 0.025)
	_brilho.material_override = Pentagrama.material(Color(cor_magia, 0.0))
	_brilho.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cajado.add_child(_brilho)
	_brilho.position = ponta_cajado
	_brilho.rotation = Vector3(0, PI / 2, 0)   # de frente para quem o cultista encara (o gancho abre para o lado)
	_luz_brilho = OmniLight3D.new()
	_luz_brilho.light_color = cor_magia
	_luz_brilho.light_energy = 0.0
	_luz_brilho.omni_range = 4.0
	cajado.add_child(_luz_brilho)
	_luz_brilho.position = ponta_cajado


func _animar_brilho(alvo: float, duracao: float) -> void:
	if _brilho == null:
		return
	if _tween_brilho:
		_tween_brilho.kill()
	_tween_brilho = create_tween().set_parallel()
	_tween_brilho.tween_property(_brilho.material_override, ^"albedo_color:a", alvo, duracao)
	_tween_brilho.tween_property(_luz_brilho, ^"light_energy", alvo * 3.0, duracao)


func _apagar() -> void:
	_brilhando = false
	_animar_brilho(0.0, 0.3)
