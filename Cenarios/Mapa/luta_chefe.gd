# luta_chefe.gd — luta contra o chefe da arena (Clérigo Sombrio = "Arcebispo do Usurpador").
# O nó fica no centro da arena. A luta começa quando o Player entra na área `arena_tamanho` (centrada no nó):
#   - barra de vida grande embaixo da tela, com o nome do chefe em cima (HealthBar + DamageTrail);
#   - parede de névoa na saída da escadaria (`parede_posicao`), com colisão: não dá para fugir;
#   - música (`musica`, a do menu) em loop.
# Player morre: a luta se desfaz (névoa, barra e música somem); o Descanso renasce o chefe e a próxima entrada
# recomeça. Chefe morre: "INFIEL JULGADO", a tela escurece com a música e o jogo volta ao menu principal.
class_name LutaChefe
extends Node3D

## Caminho do chefe (relativo a este nó). Procurado de novo a cada luta (o Descanso reinstancia o chefe).
@export var caminho_chefe: NodePath = ^"../ClerigoSombrio"
@export var nome_chefe: String = "Arcebispo do Usurpador"
## Área (largura X, altura Y, profundidade Z) centrada no nó; entrar nela começa a luta.
@export var arena_tamanho: Vector3 = Vector3(62, 12, 42)
@export_group("Parede de névoa")
## Centro da base da parede (coordenadas do mundo) e tamanho.
@export var parede_posicao: Vector3 = Vector3(0, 17.4, -83)
@export var parede_largura: float = 6.6
@export var parede_altura: float = 5.0
@export_group("Música")
@export var musica: AudioStream = preload("res://Audio/Musica/menu_principal.mp3")
@export var volume_musica_db: float = -3.0
@export var fade_musica: float = 2.0
@export_group("Vitória")
@export_file("*.tscn") var cena_menu: String = "res://Menus/MenuPrincipal/MenuPrincipal.tscn"
## Tempo com "INFIEL JULGADO" na tela antes de escurecer, e duração do escurecimento.
@export var tempo_mensagem: float = 4.0
@export var escurecer: float = 2.0

var _player: Player
var _chefe: Inimigo
var _ativa := false
var _vencida := false
var _parede: StaticBody3D
var _mat_parede: ShaderMaterial
var _tocador: AudioStreamPlayer
var _camada: CanvasLayer
var _painel: Control
var _barra: HealthBar
var _texto: Label


func _ready() -> void:
	_criar_hud()
	_tocador = AudioStreamPlayer.new()
	var s := musica.duplicate() as AudioStream   # cópia: o loop não muda a música do menu
	if s is AudioStreamMP3 or s is AudioStreamOggVorbis:
		s.loop = true
	elif s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_tocador.stream = s
	add_child(_tocador)


func _physics_process(_delta: float) -> void:
	if _ativa or _vencida:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
		_player.morreu.connect(_ao_player_morrer)
	if _player.morto:
		return
	var local := global_transform.affine_inverse() * _player.global_position
	if absf(local.x) < arena_tamanho.x * 0.5 and absf(local.y) < arena_tamanho.y * 0.5 \
			and absf(local.z) < arena_tamanho.z * 0.5:
		_comecar()


func _comecar() -> void:
	_chefe = get_node_or_null(caminho_chefe) as Inimigo
	if _chefe == null or _chefe.health_component.get_Health() <= 0:
		return
	_ativa = true
	_chefe.health_component.died.connect(_vitoria, CONNECT_ONE_SHOT)
	_barra.bind_to(_chefe.health_component)
	_painel.modulate.a = 0.0
	_painel.show()
	create_tween().tween_property(_painel, ^"modulate:a", 1.0, 0.8)
	_criar_parede()
	_tocador.volume_db = -40.0
	_tocador.play()
	_volume(volume_musica_db, fade_musica)
	# #insira aqui o arquivo de áudio (névoa fechando)


## Player morreu: desfaz a luta (o Descanso renasce o chefe; entrar de novo recomeça).
func _ao_player_morrer() -> void:
	if not _ativa or _vencida:
		return
	_ativa = false
	if is_instance_valid(_chefe) and _chefe.health_component.died.is_connected(_vitoria):
		_chefe.health_component.died.disconnect(_vitoria)
	_chefe = null
	create_tween().tween_property(_painel, ^"modulate:a", 0.0, 1.0).finished.connect(_painel.hide)
	await _volume(-40.0, 1.5)
	_tocador.stop()
	_tirar_parede()


func _vitoria() -> void:
	_vencida = true
	_ativa = false
	if is_instance_valid(_player):
		_player.invulneravel = true   # nada mais o machuca até a troca de cena
	create_tween().tween_property(_painel, ^"modulate:a", 0.0, 1.5)
	_tirar_parede()
	# #insira aqui o arquivo de áudio (vitória)
	_texto.modulate.a = 0.0
	_texto.show()
	create_tween().tween_property(_texto, ^"modulate:a", 1.0, 1.2)
	await get_tree().create_timer(tempo_mensagem).timeout
	_voltar_ao_menu()


## Cortina na raiz da árvore (sobrevive à troca de cena, como a do menu): escurece com a música, troca para o menu e
## clareia; a música do menu começa sozinha lá.
func _voltar_ao_menu() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 100
	var cortina := ColorRect.new()
	cortina.color = Color(0, 0, 0, 0)
	cortina.mouse_filter = Control.MOUSE_FILTER_STOP
	cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(cortina)
	get_tree().root.add_child(camada)
	_volume(-40.0, escurecer)
	var t := camada.create_tween()
	t.tween_property(cortina, ^"color:a", 1.0, escurecer)
	t.tween_callback(func():
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().change_scene_to_file(cena_menu))
	t.tween_interval(0.3)
	t.tween_property(cortina, ^"color:a", 0.0, 1.0)
	t.tween_callback(camada.queue_free)


func _volume(alvo_db: float, tempo: float) -> void:
	await create_tween().tween_property(_tocador, ^"volume_db", alvo_db, tempo).finished


# --- Parede de névoa ----------------------------------------------------------------------------------------------

func _criar_parede() -> void:
	_tirar_parede()
	_parede = StaticBody3D.new()
	_parede.name = "ParedeNevoa"
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(parede_largura, parede_altura + 4.0, 0.6)   # mais alta que o visual: não dá para pular
	forma.shape = caixa
	forma.position.y = (parede_altura + 4.0) * 0.5
	_parede.add_child(forma)
	_mat_parede = ShaderMaterial.new()
	_mat_parede.shader = preload("res://Cenarios/Mapa/parede_nevoa.gdshader")
	_mat_parede.set_shader_parameter(&"intensidade", 0.0)
	for dz in [-0.15, 0.15]:   # duas camadas: dá volume visto de lado
		var quad := QuadMesh.new()
		quad.size = Vector2(parede_largura, parede_altura)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = _mat_parede
		mi.position = Vector3(0, parede_altura * 0.5, dz)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parede.add_child(mi)
	var luz := OmniLight3D.new()   # brilho pálido da névoa
	luz.light_color = Color(0.75, 0.8, 0.95)
	luz.light_energy = 0.8
	luz.omni_range = 5.0
	luz.position.y = 1.5
	_parede.add_child(luz)
	get_tree().current_scene.add_child(_parede)
	_parede.global_position = parede_posicao
	create_tween().tween_method(func(v: float): _mat_parede.set_shader_parameter(&"intensidade", v), 0.0, 1.0, 1.2)


func _tirar_parede() -> void:
	if not is_instance_valid(_parede):
		return
	var p := _parede
	_parede = null
	p.get_child(0).set_deferred(&"disabled", true)
	var mat := _mat_parede
	var t := p.create_tween()
	t.tween_method(func(v: float): mat.set_shader_parameter(&"intensidade", v), 1.0, 0.0, 1.2)
	t.tween_callback(p.queue_free)


# --- HUD ----------------------------------------------------------------------------------------------------------

func _criar_hud() -> void:
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman", "serif"])
	_camada = CanvasLayer.new()
	_camada.layer = 35
	add_child(_camada)

	# Barra: 70% da largura, 10 px de altura, 34 px acima da borda de baixo; nome logo acima, à esquerda.
	_painel = Control.new()
	_painel.anchor_left = 0.15
	_painel.anchor_right = 0.85
	_painel.anchor_top = 1.0
	_painel.anchor_bottom = 1.0
	_painel.offset_top = -58
	_painel.offset_bottom = -34
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.hide()
	_camada.add_child(_painel)

	var nome := Label.new()
	nome.text = nome_chefe
	nome.add_theme_font_override(&"font", fonte)
	nome.add_theme_font_size_override(&"font_size", 14)
	nome.add_theme_color_override(&"font_color", Color(0.78, 0.74, 0.7))
	nome.add_theme_color_override(&"font_outline_color", Color(0, 0, 0))
	nome.add_theme_constant_override(&"outline_size", 4)
	nome.position = Vector2(1, -4)
	_painel.add_child(nome)

	var trilha := ProgressBar.new()
	trilha.name = "DamageTrail"
	_estilo_barra(trilha, Color(0.02, 0.02, 0.02), Color(0.78, 0.6, 0.25))
	var barra := HealthBar.new()
	barra.name = "HealthBar"
	_estilo_barra(barra, Color(0, 0, 0, 0), Color(0.55, 0.06, 0.06), false)
	for b: ProgressBar in [trilha, barra]:
		b.show_percentage = false
		b.anchor_right = 1.0
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.offset_top = -10
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_painel.add_child(b)   # a trilha antes: fica atrás e o HealthBar a acha em ../DamageTrail
	_barra = barra

	_texto = Label.new()
	_texto.text = "INFIEL JULGADO"
	_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto.add_theme_font_override(&"font", fonte)
	_texto.add_theme_font_size_override(&"font_size", 44)
	_texto.add_theme_color_override(&"font_color", Color(0.85, 0.68, 0.3))
	_texto.add_theme_color_override(&"font_outline_color", Color(0, 0, 0))
	_texto.add_theme_constant_override(&"outline_size", 6)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.hide()
	_camada.add_child(_texto)


func _estilo_barra(b: ProgressBar, fundo: Color, cheio: Color, contorno := true) -> void:
	var f := StyleBoxFlat.new()
	f.bg_color = fundo
	if contorno:
		f.border_color = Color(0, 0, 0)
		f.set_border_width_all(1)
	var c := StyleBoxFlat.new()
	c.bg_color = cheio
	c.content_margin_top = 1
	c.content_margin_bottom = 1
	b.add_theme_stylebox_override(&"background", f)
	b.add_theme_stylebox_override(&"fill", c)
