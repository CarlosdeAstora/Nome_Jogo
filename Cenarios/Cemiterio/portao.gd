# portao.gd — portão de ferro de uma ou duas folhas que SÓ ABRE POR UM LADO (atalhos do mapa, ex.: o portão norte
# abre pelo lado da colina). Com o Player na área `Alcance`, E (`interagir`):
#  - do lado `lado_abre` (sinal do Z local do Player: +1 = frente/+Z do portão, -1 = trás/-Z): abre e fica aberto;
#  - do outro lado: mostra `texto_trancado` por alguns segundos (#insira aqui o som de portão travado).
# Cada folha é um Node3D filho cujo nome começa com "Folha", com a dobradiça na origem e o metadado "sentido" (+1/-1)
# tal que girar +sentido empurra a folha para -Z. As folhas giram para longe de quem empurra; a colisão
# (StaticBody3D filho de cada folha) gira junto.
class_name Portao
extends Node3D

signal aberto_agora(portao: Portao)

@export var aberto: bool = false
## Lado de onde o portão abre: +1 = lado +Z (frente) do portão, -1 = lado -Z.
@export_enum("Trás (-Z):-1", "Frente (+Z):1") var lado_abre: int = 1
## Nunca abre, por nenhum lado (portão obstruído): E mostra `texto_trancado` (vazio = não reage ao E).
@export var nunca_abre: bool = false
@export var angulo_aberto: float = 100.0
@export var tempo_abrir: float = 1.6
@export var texto_abrir: String = "E — abrir"
@export var texto_trancado: String = "Não abre por este lado"

var _player: Node3D = null

@onready var dica: Label3D = get_node_or_null(^"Dica")


func _ready() -> void:
	if aberto:
		for f in _folhas():
			f.rotation.y = _angulo(f)
	var area := get_node_or_null(^"Alcance") as Area3D
	if area:
		area.body_entered.connect(_on_entrou)
		area.body_exited.connect(_on_saiu)
	_atualizar_dica()


func _on_entrou(b: Node3D) -> void:
	if b.is_in_group(&"player"):
		_player = b
		_atualizar_dica()


func _on_saiu(b: Node3D) -> void:
	if b == _player:
		_player = null
		_atualizar_dica()


func _process(_delta: float) -> void:
	if _player and dica and dica.visible and dica.text != texto_trancado:
		_atualizar_dica()   # o texto acompanha o lado em que o Player está


func _unhandled_input(event: InputEvent) -> void:
	if aberto or _player == null or not event.is_action_pressed(&"interagir"):
		return
	if nunca_abre and texto_trancado.is_empty():
		return   # portão mudo (ex.: o de onde o protagonista veio): nem abre nem fala nada
	get_viewport().set_input_as_handled()
	if _lado_do_player() == lado_abre and not nunca_abre:
		abrir()
	elif dica:
		# #insira aqui o arquivo de áudio (portão travado)
		dica.text = texto_trancado
		dica.show()
		get_tree().create_timer(2.0).timeout.connect(_atualizar_dica)


## Abre (também pode ser chamado por script, ex.: alavanca).
func abrir() -> void:
	if aberto:
		return
	aberto = true
	# #insira aqui o arquivo de áudio (portão rangendo)
	var tw: Tween = null
	for f in _folhas():
		tw = create_tween()
		tw.tween_property(f, ^"rotation:y", _angulo(f), tempo_abrir) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_atualizar_dica()
	if tw:
		await tw.finished
	aberto_agora.emit(self)   # só depois de aberto (ex.: a NavMesh reassa com as folhas já abertas)


func _lado_do_player() -> int:
	return 1 if to_local(_player.global_position).z >= 0.0 else -1


func _atualizar_dica() -> void:
	if dica == null or not is_instance_valid(self):
		return
	dica.visible = _player != null and not aberto and not nunca_abre and _lado_do_player() == lado_abre
	dica.text = texto_abrir


## Empurrado do lado +Z, a folha vai para -Z (e vice-versa).
func _angulo(f: Node3D) -> float:
	return deg_to_rad(angulo_aberto) * float(f.get_meta(&"sentido", 1.0)) * lado_abre


func _folhas() -> Array[Node3D]:
	var r: Array[Node3D] = []
	for c in get_children():
		if c is Node3D and String(c.name).begins_with("Folha"):
			r.append(c)
	return r
