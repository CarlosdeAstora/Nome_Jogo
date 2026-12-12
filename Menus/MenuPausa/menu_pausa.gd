# menu_pausa.gd
# Menu de pausa (instanciado no Player.tscn, vale em qualquer mapa). Esc pausa o jogo (get_tree().paused) e mostra
# Voltar ao jogo / Controles / Morrer / Sair (volta ao menu principal), com o mesmo tema, cruz e painel de controles do menu principal.
# Esc de novo volta ao jogo (com os controles abertos, só fecha o painel). Este nó roda com o jogo pausado
# (process_mode ALWAYS); o Player fica parado e não recebe entrada enquanto isso.
extends CanvasLayer

## Distância (px) entre a cruz e o texto da opção selecionada.
@export var folga_cruz: float = 5.0
## "Sair" volta para esta cena (o menu principal), escurecendo a tela em `escurecer` s.
@export_file("*.tscn") var cena_menu: String = "res://Menus/MenuPrincipal/MenuPrincipal.tscn"
@export var escurecer: float = 1.0

var _saindo := false

@onready var raiz: Control = $Raiz
@onready var opcoes: VBoxContainer = $Raiz/Opcoes
@onready var botao_voltar_jogo: Button = $Raiz/Opcoes/VoltarJogo
@onready var botao_controles: Button = $Raiz/Opcoes/Controles
@onready var botao_morrer: Button = $Raiz/Opcoes/Morrer
@onready var botao_sair: Button = $Raiz/Opcoes/Sair
@onready var painel_controles: Control = $Raiz/PainelControles
@onready var botao_voltar_painel: Button = $Raiz/PainelControles/Voltar
@onready var cruz: TextureRect = $Raiz/Cruz


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.hide()
	painel_controles.hide()
	var som := SomMenu.criar(self)
	som.ligar([botao_voltar_jogo, botao_controles, botao_morrer, botao_sair, botao_voltar_painel])
	botao_voltar_jogo.pressed.connect(retomar)
	botao_controles.pressed.connect(_abrir_controles)
	botao_morrer.pressed.connect(_morrer)
	botao_sair.pressed.connect(_sair_para_menu)
	botao_voltar_painel.pressed.connect(_fechar_controles)
	for b: Button in [botao_voltar_jogo, botao_controles, botao_morrer, botao_sair, botao_voltar_painel]:
		b.focus_entered.connect(_mover_cruz.bind(b))
		b.mouse_entered.connect(b.grab_focus)   # passar o mouse seleciona (a cruz acompanha)


func pausar() -> void:
	# #insira aqui o arquivo de áudio (abrir a pausa)
	get_tree().paused = true
	Engine.time_scale = 1.0   # caso a pausa caia no meio de um hitstop
	raiz.show()
	painel_controles.hide()
	opcoes.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	botao_voltar_jogo.grab_focus.call_deferred()


func retomar() -> void:
	raiz.hide()
	cruz.hide()
	get_viewport().gui_release_focus()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## "Morrer" (para quem ficou preso no cenário): volta ao jogo e zera a vida do Player; a morte segue o fluxo normal
## ("VOCÊ MORREU", inimigos renascem, volta no altar aceso).
func _morrer() -> void:
	retomar()
	var player := get_tree().get_first_node_in_group(&"player")
	if player and not player.get(&"morto"):
		player.health_component.health = 0


## "Sair": escurece a tela e volta ao menu principal (a cortina fica na raiz e sobrevive à troca de cena).
func _sair_para_menu() -> void:
	if _saindo:
		return
	_saindo = true
	get_viewport().gui_release_focus()
	var camada := CanvasLayer.new()
	camada.layer = 100
	camada.process_mode = Node.PROCESS_MODE_ALWAYS   # o jogo está pausado
	var cortina := ColorRect.new()
	cortina.color = Color(0, 0, 0, 0)
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP
	cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(cortina)
	get_tree().root.add_child(camada)
	var t := camada.create_tween()
	t.tween_property(cortina, ^"color:a", 1.0, escurecer)
	t.tween_callback(func():
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().change_scene_to_file(cena_menu))
	t.tween_interval(0.3)
	t.tween_property(cortina, ^"color:a", 0.0, 0.8)
	t.tween_callback(camada.queue_free)


func _abrir_controles() -> void:
	painel_controles.show()
	opcoes.hide()
	botao_voltar_painel.grab_focus()


func _fechar_controles() -> void:
	painel_controles.hide()
	opcoes.show()
	botao_controles.grab_focus()


## A cruz fica à esquerda do texto da opção selecionada, centrada na altura dele (como no menu principal).
func _mover_cruz(b: Button) -> void:
	var fonte := b.get_theme_font(&"font")
	var tam := b.get_theme_font_size(&"font_size")
	var largura_texto := fonte.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var inicio_texto := b.global_position.x + (b.size.x - largura_texto) * 0.5
	cruz.global_position = Vector2(
		roundf(inicio_texto - folga_cruz - cruz.size.x),
		roundf(b.global_position.y + (b.size.y - cruz.size.y) * 0.5))
	cruz.show()
	# #insira aqui o arquivo de áudio (troca de opção)


func _unhandled_input(event: InputEvent) -> void:
	if _saindo:
		return
	if event.is_action_pressed(&"ui_cancel"):
		if not raiz.visible:
			pausar()
		elif painel_controles.visible:
			_fechar_controles()
		else:
			retomar()
		get_viewport().set_input_as_handled()
		return
	if not raiz.visible:
		return
	# Setas também navegam (o ui_up/ui_down do projeto usa W/S).
	var tecla := event as InputEventKey
	if tecla and tecla.pressed and not tecla.echo and tecla.keycode in [KEY_UP, KEY_DOWN]:
		var atual := get_viewport().gui_get_focus_owner()
		if atual:
			var vizinho := atual.find_prev_valid_focus() if tecla.keycode == KEY_UP else atual.find_next_valid_focus()
			if vizinho:
				vizinho.grab_focus()
		get_viewport().set_input_as_handled()
