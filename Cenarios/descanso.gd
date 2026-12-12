# descanso.gd — morte, descanso e respawn (a "fogueira" do jogo), criado sozinho pelo Player (Descanso.garantir).
# - Guarda, ao começar a cena, cada inimigo (grupo "enemy"): cena de origem, posição e parâmetros do Inspector.
# - Altar aceso vira o checkpoint (`altar_ativo`). Descansar nele: Player com vida, stamina e Fervor cheios e todos os
#   inimigos renascem (mortos ou vivos, voltam ao ponto inicial com vida cheia).
# - Player morre: "VOCÊ MORREU", tela escurece, inimigos renascem e o Player volta à frente do último altar aceso
#   (sem altar aceso: ao ponto onde começou a cena) com vida e stamina cheias; o Fervor fica como estava.
# Limitação: valores mudados no Inspector em nós FILHOS do inimigo (ex.: max_health do health_component) não são
# guardados; os do nó raiz do inimigo (detection_radius, leash_range...) são.
class_name Descanso
extends Node

## Tempo com "VOCÊ MORREU" na tela antes de escurecer, e durações dos escurecimentos.
const TEMPO_MORTE := 2.6
const ESCURECER := 0.9
const CLAREAR := 0.9

var player: Player
var altar_ativo: AltarMadona = null
var _inicio: Transform3D
var _inimigos: Array = []   # [{cena, pai, transform, props, no}]
var _ocupado := false
var _cortina: ColorRect
var _texto: Label


## Cria (uma vez por cena) o gerenciador e o liga ao Player.
static func garantir(p: Player) -> void:
	var cena := p.get_tree().current_scene
	if cena == null or cena.has_node(^"Descanso"):
		return
	var d := Descanso.new()
	d.name = "Descanso"
	d.player = p
	cena.add_child(d)


static func obter(no: Node) -> Descanso:
	var cena := no.get_tree().current_scene
	return cena.get_node_or_null(^"Descanso") as Descanso if cena else null


func _ready() -> void:
	_inicio = player.global_transform
	player.morreu.connect(_ao_morrer)
	_criar_tela()
	await get_tree().process_frame
	for no in get_tree().get_nodes_in_group(&"enemy"):
		if no is Personagem and no.scene_file_path != "":
			_inimigos.append({"cena": no.scene_file_path, "pai": no.get_parent(), "transform": no.global_transform,
					"props": _props(no), "no": no})


func _props(no: Node) -> Dictionary:
	var r := {}
	for p in no.get_property_list():
		var u: int = p.usage
		if u & PROPERTY_USAGE_SCRIPT_VARIABLE and u & PROPERTY_USAGE_STORAGE:
			var v = no.get(p.name)
			if not (v is Node):   # referências a nós (ex.: anim_player) apontariam para o inimigo antigo
				r[p.name] = v
	return r


## Altar aceso passa a ser o ponto de respawn.
func ativar_altar(altar: AltarMadona) -> void:
	altar_ativo = altar


## Descanso no altar: escurece, restaura o Player e renasce os inimigos.
func descansar(altar: AltarMadona) -> void:
	if _ocupado:
		return
	_ocupado = true
	altar_ativo = altar
	# Ora diante do altar (animação da Cura); a tela só escurece no gesto final. Interrompida = sem descanso.
	var orou: bool = await player.orar(altar.global_position)
	if not orou:
		_ocupado = false
		return
	await _escurecer(0.4)
	player.descansar()
	renascer_inimigos()
	await get_tree().create_timer(0.3).timeout
	await _clarear(0.6)
	_ocupado = false


func renascer_inimigos() -> void:
	for reg in _inimigos:
		if is_instance_valid(reg.no):
			reg.no.free()
		if not is_instance_valid(reg.pai):
			continue
		var novo := (load(reg.cena) as PackedScene).instantiate()
		for k in reg.props:
			novo.set(k, reg.props[k])
		reg.pai.add_child(novo)
		novo.global_transform = reg.transform
		reg.no = novo


func _ao_morrer() -> void:
	if _ocupado:
		return
	_ocupado = true
	# #insira aqui o arquivo de áudio (morte do Player / sino)
	_texto.modulate.a = 0.0
	_texto.show()
	create_tween().tween_property(_texto, ^"modulate:a", 1.0, 1.0)
	await get_tree().create_timer(TEMPO_MORTE).timeout
	await _escurecer(ESCURECER)
	_texto.hide()
	renascer_inimigos()
	var pos := _inicio.origin
	var olhar := pos + (-_inicio.basis.z)
	if is_instance_valid(altar_ativo):
		pos = altar_ativo.ponto_respawn()
		olhar = altar_ativo.global_position
	player.reviver(pos, olhar)
	await get_tree().create_timer(0.4).timeout
	await _clarear(CLAREAR)
	_ocupado = false


# --- Tela (cortina preta + texto) -------------------------------------------------------------------------------

func _criar_tela() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 40
	add_child(camada)
	_cortina = ColorRect.new()
	_cortina.color = Color(0, 0, 0, 0)
	_cortina.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cortina.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(_cortina)
	_texto = Label.new()
	_texto.text = "VOCÊ MORREU"
	_texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman", "serif"])
	_texto.add_theme_font_override(&"font", fonte)
	_texto.add_theme_font_size_override(&"font_size", 44)
	_texto.add_theme_color_override(&"font_color", Color(0.55, 0.05, 0.05))
	_texto.add_theme_color_override(&"font_outline_color", Color(0, 0, 0))
	_texto.add_theme_constant_override(&"outline_size", 6)
	_texto.hide()
	camada.add_child(_texto)


func _escurecer(t: float) -> void:
	await create_tween().tween_property(_cortina, ^"color:a", 1.0, t).finished


func _clarear(t: float) -> void:
	await create_tween().tween_property(_cortina, ^"color:a", 0.0, t).finished
