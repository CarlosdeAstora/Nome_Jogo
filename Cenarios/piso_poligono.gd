# piso_poligono.gd — piso plano (trilha/praça de cobblestone) no formato de um polígono qualquer (XZ local), em
# grade de `celula` m recortada pelo polígono: polígonos grandes tremem com o shader PS1, então o piso já sai
# subdividido. UV em metros ÷ `metros_por_textura` (densidade constante em qualquer tamanho; o material usa
# escala_uv 1). Só visual, sem colisão (quem segura o Player é o terreno): deixe o nó 3–4 cm acima do chão.
# @tool: a malha aparece no editor, mas não é salva na cena (é recriada ao abrir/rodar), como na Fileira.
@tool
class_name PisoPoligono
extends Node3D

## Vértices em ordem (horário ou anti-horário), em metros: x = X local, y = Z local.
@export var poligono: PackedVector2Array:
	set(v):
		poligono = v
		_montar()
@export var material: Material:
	set(v):
		material = v
		_montar()
@export var celula: float = 1.0:
	set(v):
		celula = maxf(v, 0.25)
		_montar()
@export var metros_por_textura: float = 3.0:
	set(v):
		metros_por_textura = maxf(v, 0.1)
		_montar()


func _ready() -> void:
	_montar()


## Atalho para pisos retangulares (de `a` a `b`, cantos opostos no XZ local).
static func retangulo(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


func _montar() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.owner == null:
			c.free()
	if poligono.size() < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var r := Rect2(poligono[0], Vector2.ZERO)
	for p in poligono:
		r = r.expand(p)
	var x0 := floorf(r.position.x / celula) * celula
	var z0 := floorf(r.position.y / celula) * celula
	var x := x0
	while x < r.end.x:
		var z := z0
		while z < r.end.y:
			var q := PackedVector2Array([Vector2(x, z), Vector2(x + celula, z),
				Vector2(x + celula, z + celula), Vector2(x, z + celula)])
			for peca in Geometry2D.intersect_polygons(q, poligono):
				var tri := Geometry2D.triangulate_polygon(peca)
				for i in tri:
					var p: Vector2 = peca[i]
					st.set_uv(p / metros_por_textura)
					st.add_vertex(Vector3(p.x, 0, p.y))
			z += celula
		x += celula
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
