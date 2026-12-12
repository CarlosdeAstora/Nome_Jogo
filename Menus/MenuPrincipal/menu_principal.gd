# menu_principal.gd
# Menu principal (layout do Carlos: "Menu do Jogo.png" e "Menu de controles.png").
# Jogar carrega cena_jogar; Controles abre o painel com os comandos; Sair fecha o jogo.
# Navegação: mouse, W/S ou setas, Enter/Espaço; Esc fecha o painel de controles.
extends Control

## Cena carregada por "Jogar" (o mapa do cemitério; hoje o rascunho em CSG).
@export_file("*.tscn") var cena_jogar: String = "res://Cenarios/Mapa/mapa_jogo.tscn"
## Distância (px) entre a cruz e o texto da opção selecionada.
@export var folga_cruz: float = 5.0
## Ao clicar em Jogar: tempo (s) para a tela escurecer e a música sumir.
@export var fade_saida: float = 1.0
## Tempo (s) para o nível aparecer saindo do preto.
@export var fade_entrada: float = 0.8

var _saindo := false

@onready var opcoes: VBoxContainer = $Opcoes
@onready var botao_jogar: Button = $Opcoes/Jogar
@onready var botao_controles: Button = $Opcoes/Controles
@onready var botao_sair: Button = $Opcoes/Sair
@onready var painel_controles: Control = $PainelControles
@onready var botao_voltar: Button = $PainelControles/Voltar
@onready var cruz: TextureRect = $Cruz


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	painel_controles.hide()
	var som := SomMenu.criar(self)
	# O som vem antes das ações (o Jogar começa a transição; o Sair espera o som acabar).
	som.ligar([botao_jogar, botao_controles, botao_sair, botao_voltar])
	botao_jogar.pressed.connect(_jogar)
	botao_controles.pressed.connect(_abrir_controles)
	botao_sair.pressed.connect(func():
		_saindo = true
		get_viewport().gui_release_focus()
		som.sair())
	botao_voltar.pressed.connect(_fechar_controles)
	for b: Button in [botao_jogar, botao_controles, botao_sair, botao_voltar]:
		b.focus_entered.connect(_mover_cruz.bind(b))
		b.mouse_entered.connect(b.grab_focus)   # passar o mouse seleciona (a cruz acompanha)
	get_viewport().size_changed.connect(func(): _mover_cruz.call_deferred(get_viewport().gui_get_focus_owner()))
	botao_jogar.grab_focus.call_deferred()


## A cruz fica à esquerda do texto da opção selecionada, centrada na altura dele.
func _mover_cruz(botao: Control) -> void:
	if not botao is Button:
		return
	var b := botao as Button
	var fonte := b.get_theme_font(&"font")
	var tam := b.get_theme_font_size(&"font_size")
	var largura_texto := fonte.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var inicio_texto := b.global_position.x + (b.size.x - largura_texto) * 0.5
	cruz.global_position = Vector2(
		roundf(inicio_texto - folga_cruz - cruz.size.x),
		roundf(b.global_position.y + (b.size.y - cruz.size.y) * 0.5))
	cruz.show()
	# #insira aqui o arquivo de áudio (troca de opção)


## Escurece a tela e some com a música, troca para o nível e clareia de novo. A cortina preta fica na raiz da árvore
## (sobrevive à troca de cena) e o tween é dela; ela se apaga no fim.
func _jogar() -> void:
	if _saindo:
		return
	if not ResourceLoader.exists(cena_jogar):
		push_warning("Menu: cena de jogo não encontrada: %s" % cena_jogar)
		return
	_saindo = true
	get_viewport().gui_release_focus()   # Enter/Espaço não acionam mais nenhum botão
	cruz.hide()
	var camada := CanvasLayer.new()
	camada.layer = 100   # acima do HUD do nível
	var cortina := ColorRect.new()
	cortina.color = Color(0, 0, 0, 0)
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP   # bloqueia cliques durante a transição
	cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(cortina)
	get_tree().root.add_child(camada)

	var musica := $Musica as AudioStreamPlayer
	var volume_inicial := db_to_linear(musica.volume_db)
	create_tween().tween_method(func(v: float): musica.volume_db = linear_to_db(maxf(v, 0.0001)),
		volume_inicial, 0.0, fade_saida)

	var t := camada.create_tween()
	t.tween_property(cortina, ^"color:a", 1.0, fade_saida)
	t.tween_callback(get_tree().change_scene_to_file.bind(cena_jogar))
	t.tween_interval(0.15)   # deixa o nível montar um quadro antes de clarear
	t.tween_property(cortina, ^"color:a", 0.0, fade_entrada)
	t.tween_callback(camada.queue_free)


func _abrir_controles() -> void:
	painel_controles.show()
	opcoes.hide()
	botao_voltar.grab_focus()


func _fechar_controles() -> void:
	painel_controles.hide()
	opcoes.show()
	botao_controles.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _saindo:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") and painel_controles.visible:
		_fechar_controles()
		get_viewport().set_input_as_handled()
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
