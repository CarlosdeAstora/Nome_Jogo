# espalhar_na_colina.gd — espalha cópias das malhas de um .glb (lírios, cruzes) sobre o chão, num anel em volta
# deste nó, no início do jogo. Cada variante vira um MultiMeshInstance3D (milhares de flores custam pouco).
# O chão é achado por raio de cima para baixo (precisa ter colisão, camada `mascara_chao`).
# Deixa livre uma faixa reta (a trilha/escadaria) que sai do centro na direção `direcao_trilha`.
# Opcional: caixa de colisão por cópia (cruzes), para o Player não atravessar.
class_name EspalharNaColina
extends Node3D

## .glb com as variantes (cada MeshInstance3D do arquivo é uma variante).
@export var modelo: PackedScene
@export var quantidade: int = 2000
@export var semente: int = 1
## Anel (m, no plano XZ, em volta deste nó).
@export var raio_min: float = 10.0
@export var raio_max: float = 40.0
## Trilha livre: largura (m) e direção (XZ, local) em que ela sai do centro. Largura 0 = sem trilha.
@export var largura_trilha: float = 4.0
@export var direcao_trilha: Vector2 = Vector2(0, 1)
@export var escala_min: float = 0.85
@export var escala_max: float = 1.2
## Inclinação aleatória máxima (graus), além de seguir a normal do chão (`seguir_normal`).
@export var inclinacao_max: float = 8.0
@export_range(0.0, 1.0) var seguir_normal: float = 0.5
## Afunda a base no chão (m), para não flutuar em encostas.
@export var afundar: float = 0.05
@export_flags_3d_physics var mascara_chao: int = 1
## Caixa de colisão por cópia (tamanho, base no chão). Zero = sem colisão.
@export var colisao_caixa: Vector3 = Vector3.ZERO
## Só aceita pontos de chão com altura global nessa faixa (ex.: cruzes só na encosta, não no cemitério plano).
@export var altura_min: float = -1000.0
@export var altura_max: float = 1000.0
## Liga = a faixa livre da trilha atravessa o anel inteiro (dos dois lados do centro), não só a metade da frente.
@export var trilha_inteira: bool = false
## Retângulo no plano XZ GLOBAL (x, z, largura, profundidade) onde nada é posto (ex.: o cemitério cercado; o raio
## acharia o telhado dos mausoléus como chão). Tamanho zero = desligado.
@export var area_proibida: Rect2 = Rect2()


func _ready() -> void:
	if modelo == null:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame   # deixa a colisão do chão (CSG) ficar pronta
	var malhas: Array[Mesh] = []
	var cena := modelo.instantiate()
	for n in cena.find_children("*", "MeshInstance3D", true, false):
		malhas.append((n as MeshInstance3D).mesh)
	cena.free()
	if malhas.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var por_malha: Array = []
	for m in malhas:
		por_malha.append([])
	var espaco := get_world_3d().direct_space_state
	var trilha := direcao_trilha.normalized()
	var tentativas := 0
	var feitas := 0
	while feitas < quantidade and tentativas < quantidade * 4:
		tentativas += 1
		var a := rng.randf() * TAU
		var r := sqrt(lerpf(raio_min * raio_min, raio_max * raio_max, rng.randf()))
		var p := Vector2(cos(a), sin(a)) * r
		if largura_trilha > 0.0 and (trilha_inteira or p.dot(trilha) > 0.0) \
				and absf(p.cross(trilha)) < largura_trilha * 0.5:
			continue
		var de := to_global(Vector3(p.x, 200.0, p.y))
		if area_proibida.has_area() and area_proibida.has_point(Vector2(de.x, de.z)):
			continue
		var consulta := PhysicsRayQueryParameters3D.create(de, de + Vector3.DOWN * 400.0, mascara_chao)
		var acerto := espaco.intersect_ray(consulta)
		if acerto.is_empty() or acerto.position.y < altura_min or acerto.position.y > altura_max:
			continue
		var normal: Vector3 = Vector3.UP.lerp(acerto.normal, seguir_normal).normalized()
		var base := Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, rng.randf() * TAU)
		base = base * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-inclinacao_max, inclinacao_max)))
		base = base * Basis(Vector3.FORWARD, deg_to_rad(rng.randf_range(-inclinacao_max, inclinacao_max)))
		base = base.scaled(Vector3.ONE * rng.randf_range(escala_min, escala_max))
		var t := Transform3D(base, acerto.position - normal * afundar)
		por_malha[rng.randi() % malhas.size()].append(global_transform.affine_inverse() * t)
		feitas += 1
	for i in malhas.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malhas[i]
		mm.instance_count = por_malha[i].size()
		for k in por_malha[i].size():
			mm.set_instance_transform(k, por_malha[i][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if colisao_caixa == Vector3.ZERO \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)
		if colisao_caixa != Vector3.ZERO:
			var corpo := StaticBody3D.new()
			add_child(corpo)
			var forma := BoxShape3D.new()
			forma.size = colisao_caixa
			for t: Transform3D in por_malha[i]:
				var c := CollisionShape3D.new()
				c.shape = forma
				c.transform = Transform3D(t.basis.orthonormalized(), t.origin + t.basis.y.normalized() * colisao_caixa.y * 0.5)
				corpo.add_child(c)
