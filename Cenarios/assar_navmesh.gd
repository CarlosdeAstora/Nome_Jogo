# assar_navmesh.gd — NavigationRegion3D que assa a malha de navegação ao iniciar a cena, a partir das COLISÕES
# estáticas de tudo o que estiver no grupo da navigation_mesh (padrão "navegavel"; marcar a raiz do mapa). Assim
# entram também as cópias geradas por script (cercas da Fileira, parede da FlorestaFalsa), que não ficam salvas na cena
# e por isso não entram num bake feito no editor. Visual (textura, trilha, MultiMesh) não importa: só colisão.
# Armadilha (Godot 4.7): depois de assar em tempo de execução, a região no NavigationServer continua com a malha
# antiga (vazia; bounds 0, inimigos parados em RETURNING). Por isso a malha é reatribuída a cada bake.
# reassar(): monta de novo (ex.: ligar o sinal `aberto_agora` de um Portao aqui, para o atalho entrar na navegação).
extends NavigationRegion3D

signal assada


func _ready() -> void:
	bake_finished.connect(_ao_assar)
	await get_tree().physics_frame
	await get_tree().physics_frame
	bake_navigation_mesh(true)


## Monta a malha de novo. O argumento é ignorado (permite ligar sinais que passam um parâmetro, como o do portão).
func reassar(_quem: Variant = null) -> void:
	if not is_baking():
		bake_navigation_mesh(true)
	else:
		bake_finished.connect(reassar.bind(null), CONNECT_ONE_SHOT)   # termina o atual e monta de novo


func _ao_assar() -> void:
	var nm := navigation_mesh
	navigation_mesh = null
	navigation_mesh = nm
	assada.emit()
