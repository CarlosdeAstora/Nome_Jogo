# cruz_fervor.gd — Fervor no HUD: uma cruz que se enche de dourado de baixo para cima.
# Desenhada em pixels (o HUD é medido em pixels de 720x480). O Player chama definir(atual, maximo).
# No cruzamento dos braços mostra o Fervor atual em número.
class_name CruzFervor
extends Control

## Largura dos braços da cruz (px).
@export var espessura: int = 18
## Altura total e largura do braço horizontal (px, sem o contorno).
@export var altura: int = 78
@export var largura: int = 54
## Distância do topo até o braço horizontal (px).
@export var altura_braco: int = 18
## Número do Fervor no centro da cruz.
@export var tamanho_numero: int = 16
@export var cor_numero: Color = Color(1.0, 0.97, 0.88, 1.0)
@export var contorno_numero: int = 4
@export var cor_contorno: Color = Color(0.06, 0.05, 0.04, 1.0)
@export var cor_vazia: Color = Color(0.22, 0.2, 0.18, 1.0)
@export var cor_fervor: Color = Color(0.95, 0.72, 0.2, 1.0)
## Cor quando a cruz está cheia.
@export var cor_cheia: Color = Color(1.0, 0.9, 0.5, 1.0)

var _fracao: float = 0.0
var _atual: int = 0
var _fonte: SystemFont


func _ready() -> void:
	custom_minimum_size = Vector2(largura + 2, altura + 2)
	_fonte = SystemFont.new()
	_fonte.font_names = PackedStringArray(["Georgia", "Cambria", "Times New Roman", "serif"])
	_fonte.antialiasing = TextServer.FONT_ANTIALIASING_NONE


func definir(atual: int, maximo: int) -> void:
	_atual = atual
	_fracao = clampf(float(atual) / maxf(maximo, 1), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var meio := (largura - espessura) / 2
	# Retângulos da cruz (com 1 px de margem para o contorno).
	var vertical := Rect2i(1 + meio, 1, espessura, altura)
	var horizontal := Rect2i(1, 1 + altura_braco, largura, espessura)
	for r in [vertical, horizontal]:
		draw_rect(Rect2(r.grow(1)), cor_contorno)
	for r in [vertical, horizontal]:
		draw_rect(Rect2(r), cor_vazia)
	if _fracao > 0.0:
		# Altura cheia em pixels inteiros; qualquer Fervor mostra pelo menos 1 px.
		var px := maxi(1, int(ceil(_fracao * altura)))
		var topo := 1 + altura - px
		var cor := cor_cheia if _fracao >= 1.0 else cor_fervor
		for r in [vertical, horizontal]:
			var corte := (r as Rect2i).intersection(Rect2i(0, topo, largura + 2, px))
			if corte.size.x > 0 and corte.size.y > 0:
				draw_rect(Rect2(corte), cor)
	# Número no cruzamento dos braços, centralizado.
	var texto := str(_atual)
	var tam := _fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_numero)
	var centro := Vector2(1 + largura / 2.0, 1 + altura_braco + espessura / 2.0)
	var base := Vector2(round(centro.x - tam.x / 2.0),
			round(centro.y + (_fonte.get_ascent(tamanho_numero) - _fonte.get_descent(tamanho_numero)) / 2.0))
	draw_string_outline(_fonte, base, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_numero, contorno_numero, cor_contorno)
	draw_string(_fonte, base, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho_numero, cor_numero)
