# postura_component.gd
# Postura (equilíbrio) de um personagem. Golpes recebidos e golpes desviados (deflect) a enchem;
# cheia = postura quebrada (stance break): o dono fica atordoado e vulnerável.
# Depois de um tempo sem receber dano de postura, ela se recupera sozinha.
class_name PosturaComponent
extends Node

signal postura_mudou(atual: float, maximo: float)
signal postura_quebrada

## Postura máxima: ao chegar nela, a postura quebra.
@export var max_postura: float = 100.0
## Segundos sem receber dano de postura até ela começar a se recuperar.
@export var atraso_recuperacao: float = 3.0
## Recuperação por segundo, depois do atraso.
@export var recuperacao_por_segundo: float = 10.0

var postura: float = 0.0:
	set(valor):
		postura = clampf(valor, 0.0, max_postura)
		postura_mudou.emit(postura, max_postura)

## Enquanto quebrada, não acumula nem se recupera (o dono decide quando zerar, com zerar()).
var quebrada: bool = false
var _tempo_sem_dano: float = 0.0


func adicionar(valor: float) -> void:
	if quebrada or valor <= 0.0:
		return
	_tempo_sem_dano = 0.0
	postura += valor
	if postura >= max_postura:
		quebrada = true
		postura_quebrada.emit()


## Fim do atordoamento: postura volta a zero.
func zerar() -> void:
	quebrada = false
	_tempo_sem_dano = 0.0
	postura = 0.0


func _physics_process(delta: float) -> void:
	if quebrada or postura <= 0.0:
		return
	_tempo_sem_dano += delta
	if _tempo_sem_dano >= atraso_recuperacao:
		postura -= recuperacao_por_segundo * delta
