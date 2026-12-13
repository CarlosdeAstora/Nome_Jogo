# queima_morte.gd — o corpo de um inimigo morto pega fogo e some (13/12/2026, pedido do Carlos).
# Criado pelo Inimigo no fim do clipe de morte (`QueimaMorte.queimar`). Tudo por código:
#   - chamas (quadradinhos aditivos subindo) saindo de pontos ao longo dos ossos do esqueleto, na pose em que ele caiu;
#   - luz laranja tremulando;
#   - o corpo carboniza e se desfaz em blocos com brasa na borda (`queima`, instance uniform do ps1.gdshader);
#   - no fim, o inimigo é apagado (queue_free).
# Malhas que não usam o ps1.gdshader (brilhos, ícones) somem no começo.
class_name QueimaMorte
extends Node3D

const SHADER_PS1 := "res://Shaders/ps1.gdshader"

## Segundos do corpo inteiro queimando (carboniza na 1ª metade, desfaz-se na 2ª).
var duracao := 3.0
var cor_luz := Color(1.0, 0.45, 0.12)
var _alvo: Node3D
var _esqueleto: Skeleton3D
var _particulas: CPUParticles3D
var _luz: OmniLight3D
var _malhas: Array[GeometryInstance3D] = []
var _tempo := 0.0
var _acabou := false


## Começa a queimar `alvo` (um Inimigo morto). `esqueleto` dá a pose para as chamas (sem ele, uma caixa no corpo).
static func queimar(alvo: Node3D, esqueleto: Skeleton3D, segundos: float = 3.0) -> QueimaMorte:
	var q := QueimaMorte.new()
	q.name = "QueimaMorte"
	q._alvo = alvo
	q._esqueleto = esqueleto
	q.duracao = segundos
	alvo.add_child(q)
	return q


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_separar_malhas()
	_criar_chamas()
	_criar_luz()


## Meio do corpo caído (onde fica a luz; o Inimigo toca o som da queima aqui).
func centro() -> Vector3:
	return _luz.global_position if _luz else _alvo.global_position


func _process(delta: float) -> void:
	if _acabou:
		return
	_tempo += delta
	var t := clampf(_tempo / duracao, 0.0, 1.0)
	for m in _malhas:
		if is_instance_valid(m):
			m.set_instance_shader_parameter(&"queima", t)
	# chamas: acendem em 0,4 s, ficam fortes e apagam no último quarto
	var forca := minf(_tempo / 0.4, 1.0) * (1.0 - smoothstep(0.75, 1.0, t))
	if _particulas:
		_particulas.color = Color(1, 1, 1, forca)
		_particulas.scale_amount_min = 0.6 + 0.6 * forca
		_particulas.scale_amount_max = 1.2 + 0.8 * forca
	if _luz:
		var tremor := 0.82 + 0.1 * sin(_tempo * 23.0) + 0.08 * sin(_tempo * 37.0 + 1.3)
		_luz.light_energy = 3.2 * forca * tremor
	if t >= 1.0:
		_acabou = true
		if _particulas:
			_particulas.emitting = false
		var tw := create_tween()
		tw.tween_interval(_particulas.lifetime if _particulas else 0.0)
		tw.tween_callback(_alvo.queue_free)


## Malhas do ps1 queimam; as outras (brilho do cajado, ícones...) somem já.
func _separar_malhas() -> void:
	for n in _alvo.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g == null or g is CPUParticles3D or g is GPUParticles3D or not g.is_visible_in_tree():
			continue
		if _usa_ps1(g):
			_malhas.append(g)
		else:
			g.visible = false


func _usa_ps1(g: GeometryInstance3D) -> bool:
	var mats: Array[Material] = [g.material_override]
	var mi := g as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			mats.append(mi.get_active_material(s))
	for m in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path == SHADER_PS1:
			return true
	return false


## Pontos ao longo de cada osso (entre ele e o pai), na pose atual; ossos esticados demais (o corte do Sacrificado)
## não contam, senão sairia fogo no ar entre as metades.
func _pontos() -> PackedVector3Array:
	var pts := PackedVector3Array()
	if _esqueleto == null:
		for i in 40:
			pts.append(_alvo.global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.1, 1.6), randf_range(-0.3, 0.3)))
		return pts
	# ragdoll: a pose lida do esqueleto seria a da animação parada; as peças físicas dizem onde o corpo está
	var pecas := _esqueleto.find_children("*", "PhysicalBone3D", true, false)
	if not pecas.is_empty():
		for pb in pecas:
			var forma := pb.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
			var meio := 0.1
			if forma and forma.shape is CapsuleShape3D:
				meio = (forma.shape as CapsuleShape3D).height * 0.5 * (pb as Node3D).global_basis.get_scale().x
			var eixo := -(pb as Node3D).global_basis.z.normalized()   # ao longo do osso
			var n := maxi(2, int(meio * 2.0 / 0.08))
			for k in n:
				pts.append((pb as Node3D).global_position + eixo * lerpf(-meio, meio, (k + 0.5) / n))
		return pts
	var xf := _esqueleto.global_transform
	var escala := xf.basis.get_scale().x
	for i in _esqueleto.get_bone_count():
		var p := _esqueleto.get_bone_parent(i)
		var b := xf * _esqueleto.get_bone_global_pose(i).origin
		pts.append(b)
		if p < 0 or _esqueleto.get_bone_parent(p) < 0:
			continue   # o osso Root fica no chão, fora do corpo
		var a := xf * _esqueleto.get_bone_global_pose(p).origin
		var repouso := (_esqueleto.get_bone_global_rest(i).origin - _esqueleto.get_bone_global_rest(p).origin).length() * escala
		if a.distance_to(b) > repouso * 1.5 + 0.05:
			continue
		var n := maxi(1, int(a.distance_to(b) / 0.08))
		for k in n:
			pts.append(a.lerp(b, (k + 0.5) / n))
	return pts


func _criar_chamas() -> void:
	_particulas = CPUParticles3D.new()
	_particulas.name = "Chamas"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	_particulas.mesh = quad
	var pts := _pontos()
	_particulas.amount = clampi(pts.size() * 3, 90, 260)
	_particulas.lifetime = 0.75
	_particulas.local_coords = false
	_particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_particulas.emission_points = pts
	_particulas.direction = Vector3.UP
	_particulas.spread = 25.0
	_particulas.initial_velocity_min = 0.4
	_particulas.initial_velocity_max = 1.1
	_particulas.gravity = Vector3(0, 1.2, 0)   # sobe
	_particulas.damping_min = 0.4
	_particulas.damping_max = 0.9
	var encolher := Curve.new()
	encolher.add_point(Vector2(0.0, 1.0))
	encolher.add_point(Vector2(1.0, 0.2))
	_particulas.scale_amount_curve = encolher
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	rampa.colors = PackedColorArray([Color(1.0, 0.95, 0.6, 1.0), Color(1.0, 0.6, 0.12, 0.95),
			Color(0.85, 0.18, 0.04, 0.7), Color(0.25, 0.04, 0.02, 0.0)])
	_particulas.color_ramp = rampa
	_particulas.color = Color(1, 1, 1, 0)
	add_child(_particulas)
	_particulas.emitting = true


func _criar_luz() -> void:
	_luz = OmniLight3D.new()
	_luz.name = "Luz"
	_luz.light_color = cor_luz
	_luz.light_energy = 0.0
	_luz.omni_range = 5.0
	_luz.shadow_enabled = false
	add_child(_luz)
	var pts := _particulas.emission_points
	var centro := Vector3.ZERO
	for p in pts:
		centro += p
	_luz.global_position = (centro / maxf(pts.size(), 1)) + Vector3.UP * 0.4
