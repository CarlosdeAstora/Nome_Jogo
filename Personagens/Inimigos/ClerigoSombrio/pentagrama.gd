# pentagrama.gd — malha de pentagrama (aro + estrela de 5 pontas em fitas finas) e material brilhante,
# usados pela magia do Clérigo Sombrio (brilho do cajado e pentagramas flutuantes). Tudo por código.
class_name Pentagrama
extends RefCounted

static var _cache: Dictionary = {}


## Aro + estrela no plano XY (normal +Z), centrados na origem. `largura` = espessura das fitas (m).
static func malha(raio: float, largura: float) -> ArrayMesh:
	var chave := "%.3f_%.3f" % [raio, largura]
	if _cache.has(chave):
		return _cache[chave]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# aro: 20 trechos
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		_quad(st, d0 * (raio - largura / 2), d0 * (raio + largura / 2), d1 * (raio + largura / 2), d1 * (raio - largura / 2))
	# estrela: liga cada ponta à segunda seguinte (ponta para cima)
	var pontas: Array[Vector3] = []
	for i in 5:
		var a := PI / 2 + TAU * i / 5
		pontas.append(Vector3(cos(a), sin(a), 0) * raio * 0.97)
	for i in 5:
		var p0 := pontas[i]
		var p1 := pontas[(i + 2) % 5]
		var lado := (p1 - p0).cross(Vector3.FORWARD).normalized() * largura / 2
		_quad(st, p0 - lado, p0 + lado, p1 + lado, p1 - lado)
	var m := st.commit()
	_cache[chave] = m
	return m


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_normal(Vector3.BACK)
		st.add_vertex(v)


## Material sem luz, aditivo, dos dois lados, sem sombra: brilha no escuro. `cor.a` = intensidade.
static func material(cor: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = cor
	return m
