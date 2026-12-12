# som_menu.gd
# Som de confirmar uma opção nos menus (principal e pausa): um dos cortes de lâmina na carne
# (Personagem.SONS_CORTE, sorteio sem repetir). Toca mesmo com o jogo pausado.
# Uso: SomMenu.criar(self) no _ready; tocar() ao confirmar; await sair() para fechar o jogo depois do som.
class_name SomMenu
extends AudioStreamPlayer

const VOLUME_DB := -3.0


static func criar(dono: Node) -> SomMenu:
	var som := SomMenu.new()
	som.stream = SomEfeito.sorteio(Personagem.SONS_CORTE)
	som.volume_db = VOLUME_DB
	som.process_mode = Node.PROCESS_MODE_ALWAYS
	dono.add_child(som)
	return som


## Liga o som ao "pressed" de cada botão.
func ligar(botoes: Array) -> void:
	for b: BaseButton in botoes:
		b.pressed.connect(tocar)


func tocar() -> void:
	play()


## Fecha o jogo depois que o som termina (quit() na hora cortaria o som).
func sair() -> void:
	if playing:
		await finished
	get_tree().quit()
