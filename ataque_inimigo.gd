# ataque_inimigo.gd
# Um ataque de um inimigo: a sequência de clipes (um golpe ou um combo) e as regras de uso dele.
# Cada inimigo lista os seus em `ataques` (Inimigo); a IA sorteia pelo peso entre os que já saíram do cooldown.
class_name AtaqueInimigo
extends Resource

@export var nome: StringName = &""
## Clipes em ordem (do AnimationPlayer do inimigo). Cada clipe chama ataque_aviso / ataque_impacto /
## ataque_emendar pelas faixas de método.
@export var clipes: Array[StringName] = []
## Peso no sorteio entre os ataques disponíveis (maior = mais frequente).
@export var peso: float = 1.0
## Tempo (s) mínimo entre dois usos DESTE ataque, contado a partir do início dele.
## Ataques fortes ganham um valor alto para não serem repetidos.
@export var cooldown: float = 0.0
## Chance (0–1) de emendar cada próximo clipe da sequência (decidida em cada ataque_emendar).
@export_range(0.0, 1.0) var chance_combo: float = 0.7
## Dano de cada golpe deste ataque.
@export var dano: float = 15.0
## Ataque ardiloso (agarrão, magia...): acende o brilho de aviso e não pode ser defletido.
## Ataques normais não brilham: a animação precisa ser legível sozinha.
## #insira aqui: o Player recusar o deflect de ataque ardiloso (ainda não existe nenhum).
@export var ardiloso: bool = false
## Distância (m) ao alvo em que o ataque pode sair. alcance_max 0 = attack_radius do inimigo.
## Ataque com alcance_min > attack_radius (ex.: bote) sai durante a perseguição.
@export var alcance_min: float = 0.0
@export var alcance_max: float = 0.0
## Sai na hora (ignora o intervalo entre ataques, mas não o cooldown próprio) se o alvo começar a conjurar a
## Cura dentro do alcance (até alcance_max).
@export var pune_cura: bool = false
