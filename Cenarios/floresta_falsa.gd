# floresta_falsa.gd — floresta de fundo em volta do mapa (só cenário, não se entra nela).
# Preenche a faixa entre o retângulo `tamanho` (centrado neste nó, plano XZ) e `tamanho + 2 × faixa` com cópias das
# cenas de `arvores` (mais densas para fora) e, mais esparsos, `extras` (espinhos, rochas). Tudo em MultiMesh (um por
# malha), sem colisão própria: uma `parede_invisivel` na borda interna impede o Player de entrar. Atrás de tudo, um
# `fundo_sombra` (paredes escuras sem luz) tapa o céu entre os troncos; com a névoa, parece mata fechada.
# Gera no _ready (rodando o jogo) e também no editor (@tool) para visualizar; nada é salvo na cena.
@tool
class_name FlorestaFalsa
extends Node3D

@export var arvores: Array[PackedScene] = []:
	set(v):
		arvores = v
		_regerar()
@export var extras: Array[PackedScene] = []:
	set(v):
		extras = v
		_regerar()
## Retângulo livre (o mapa), em metros (X, Z).
@export var tamanho := Vector2(40, 40):
	set(v):
		tamanho = v
		_regerar()
## Profundidade da faixa de floresta em volta.
@export var faixa := 22.0:
	set(v):
		faixa = v
		_regerar()
@export var quantidade_arvores := 220:
	set(v):
		quantidade_arvores = v
		_regerar()
@export var quantidade_extras := 120:
	set(v):
		quantidade_extras = v
		_regerar()
@export var escala := Vector2(0.8, 1.5):
	set(v):
		escala = v
		_regerar()
@export var semente := 1:
	set(v):
		semente = v
		_regerar()
@export var parede_invisivel := true
@export var altura_parede := 8.0
@export var fundo_sombra := true:
	set(v):
		fundo_sombra = v
		_regerar()
@export var cor_sombra := Color(0.06, 0.05, 0.06):
	set(v):
		cor_sombra = v
		_regerar()
@export var altura_sombra := 14.0

var _gerados: Array[Node] = []


func _ready() -> void:
	_regerar()


func _regerar() -> void:
	if not is_inside_tree():
		return
	for n in _gerados:
		if is_instance_valid(n):
			n.queue_free()
	_gerados.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	_espalhar(arvores, quantidade_arvores, rng, 1.6, escala)
	_espalhar(extras, quantidade_extras, rng, 1.0, Vector2(0.8, 1.3))
	if fundo_sombra:
		_criar_sombra()
	if parede_invisivel and not Engine.is_editor_hint():
		_criar_parede()


## Ponto aleatório na faixa; `vies` > 1 empurra para a borda de fora.
func _ponto(rng: RandomNumberGenerator, vies: float) -> Vector2:
	var meio := tamanho / 2.0
	var prof := faixa * pow(rng.randf(), 1.0 / vies)      # distância para fora do retângulo
	var lado := rng.randi() % 4
	var ext := meio + Vector2(faixa, faixa)                 # a faixa cobre também os cantos
	match lado:
		0: return Vector2(rng.randf_range(-ext.x, ext.x), -meio.y - prof)
		1: return Vector2(rng.randf_range(-ext.x, ext.x), meio.y + prof)
		2: return Vector2(-meio.x - prof, rng.randf_range(-ext.y, ext.y))
		_: return Vector2(meio.x + prof, rng.randf_range(-ext.y, ext.y))


func _espalhar(cenas: Array[PackedScene], n: int, rng: RandomNumberGenerator, vies: float, esc: Vector2) -> void:
	var validas := cenas.filter(func(c): return c != null)
	if validas.is_empty() or n <= 0:
		return
	# Malhas de cada cena (com a transformação relativa à raiz) e as transformações sorteadas por cena.
	var por_cena: Array = []
	for c in validas:
		por_cena.append({"malhas": _malhas(c), "xf": []})
	for i in n:
		var p := _ponto(rng, vies)
		var s := rng.randf_range(esc.x, esc.y)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
		b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(),
				rng.randf_range(0.0, 0.08)) * b                       # leve inclinação
		por_cena[rng.randi() % por_cena.size()].xf.append(Transform3D(b, Vector3(p.x, 0, p.y)))
	for item in por_cena:
		if item.xf.is_empty():
			continue
		for m in item.malhas:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m.mesh
			mm.instance_count = item.xf.size()
			for k in item.xf.size():
				mm.set_instance_transform(k, item.xf[k] * m.xf)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_adicionar(mmi)


func _malhas(cena: PackedScene) -> Array:
	var raiz := cena.instantiate() as Node3D
	var r: Array = []
	var pilha: Array = [raiz]
	while not pilha.is_empty():
		var n: Node = pilha.pop_back()
		if n is MeshInstance3D and n.mesh:
			var xf := Transform3D.IDENTITY
			var a: Node = n
			while a != raiz:
				xf = (a as Node3D).transform * xf
				a = a.get_parent()
			r.append({"mesh": n.mesh, "xf": xf})
		pilha.append_array(n.get_children())
	raiz.free()
	return r


func _criar_sombra() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor_sombra
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fora := tamanho / 2.0 + Vector2(faixa, faixa) + Vector2(2, 2)
	for i in 4:
		var q := QuadMesh.new()
		var comprido := fora.x * 2.0 if i < 2 else fora.y * 2.0
		q.size = Vector2(comprido, altura_sombra)
		q.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		match i:
			0: mi.position = Vector3(0, altura_sombra / 2 - 1, -fora.y)
			1: mi.position = Vector3(0, altura_sombra / 2 - 1, fora.y)
			2:
				mi.position = Vector3(-fora.x, altura_sombra / 2 - 1, 0)
				mi.rotation.y = PI / 2
			_:
				mi.position = Vector3(fora.x, altura_sombra / 2 - 1, 0)
				mi.rotation.y = PI / 2
		_adicionar(mi)


func _criar_parede() -> void:
	var corpo := StaticBody3D.new()
	corpo.name = "ParedeInvisivel"
	var meio := tamanho / 2.0
	for i in 4:
		var forma := CollisionShape3D.new()
		var caixa := BoxShape3D.new()
		var horizontal := i < 2
		caixa.size = Vector3(tamanho.x + 2 if horizontal else 1.0, altura_parede, 1.0 if horizontal else tamanho.y + 2)
		forma.shape = caixa
		var s := -1.0 if i % 2 == 0 else 1.0
		forma.position = Vector3(0, altura_parede / 2, s * (meio.y + 0.5)) if horizontal \
				else Vector3(s * (meio.x + 0.5), altura_parede / 2, 0)
		corpo.add_child(forma)
	_adicionar(corpo)


func _adicionar(n: Node) -> void:
	add_child(n)          # sem owner: não é salvo na cena
	_gerados.append(n)
