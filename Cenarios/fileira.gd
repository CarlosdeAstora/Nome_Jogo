# fileira.gd — enfileira `quantidade` cópias de uma cena ao longo do eixo X local deste nó, a cada `passo` metros
# (ex.: segmentos de cerca de 2 m). @tool: as cópias aparecem no editor, mas não são salvas na cena (são recriadas
# ao abrir/rodar). Para virar a fileira, gire este nó.
@tool
class_name Fileira
extends Node3D

@export var cena: PackedScene:
	set(v):
		cena = v
		_montar()
@export var quantidade: int = 5:
	set(v):
		quantidade = maxi(v, 0)
		_montar()
@export var passo: float = 2.0:
	set(v):
		passo = v
		_montar()


func _ready() -> void:
	_montar()


func _montar() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.owner == null:
			c.free()
	if cena == null:
		return
	for i in quantidade:
		var n := cena.instantiate() as Node3D
		n.position = Vector3(i * passo, 0, 0)
		add_child(n)
