# ragdoll.gd — corpo mole (ragdoll) para inimigos de esqueleto humanoide (13/12/2026, pedido do Carlos).
# `Ragdoll.criar(esqueleto, soltos)` monta por código um PhysicalBoneSimulator3D com um PhysicalBone3D (cápsula) por
# osso de OSSOS, ligados ao osso físico pai por juntas cônicas (limites em graus a partir da pose da morte) e começa
# a simular. Ossos em `soltos` ficam SEM junta (ex.: "Spine" no Sacrificado cortado ao meio: as metades se separam).
# As peças ficam na camada CAMADA (só colidem com o chão/cenário, camada 1): o Player passa por cima e elas não se
# chocam umas com as outras.
class_name Ragdoll
extends RefCounted

const CAMADA := 1 << 9   # camada 10 da física 3D
const MASCARA := 1       # cenário

# osso: [osso filho (direção e comprimento da cápsula; "" = eixo +Y do osso), comprimento se não houver filho,
#        raio, abertura do cone (graus), torção (graus)] — medidas no espaço do esqueleto (sem a escala da cena)
const OSSOS := {
	"Hips": ["Spine", 0.0, 0.13, 0.0, 0.0],
	"Spine": ["Chest", 0.0, 0.12, 25.0, 15.0],
	"Chest": ["UpperChest", 0.0, 0.13, 20.0, 10.0],
	"UpperChest": ["Neck", 0.0, 0.14, 20.0, 10.0],
	"Head": ["", 0.2, 0.1, 40.0, 30.0],
	"LeftUpperArm": ["LeftLowerArm", 0.0, 0.05, 80.0, 40.0],
	"LeftLowerArm": ["LeftHand", 0.0, 0.045, 70.0, 20.0],
	"RightUpperArm": ["RightLowerArm", 0.0, 0.05, 80.0, 40.0],
	"RightLowerArm": ["RightHand", 0.0, 0.045, 70.0, 20.0],
	"LeftUpperLeg": ["LeftLowerLeg", 0.0, 0.07, 60.0, 20.0],
	"LeftLowerLeg": ["LeftFoot", 0.0, 0.055, 60.0, 10.0],
	"LeftFoot": ["LeftToes", 0.0, 0.04, 30.0, 10.0],
	"RightUpperLeg": ["RightLowerLeg", 0.0, 0.07, 60.0, 20.0],
	"RightLowerLeg": ["RightFoot", 0.0, 0.055, 60.0, 10.0],
	"RightFoot": ["RightToes", 0.0, 0.04, 30.0, 10.0],
}


## Monta e já começa a simular. Devolve o simulador (os PhysicalBone3D são filhos dele).
static func criar(esq: Skeleton3D, soltos: PackedStringArray = []) -> PhysicalBoneSimulator3D:
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "Ragdoll"
	esq.add_child(sim)
	for nome in OSSOS:
		var b := esq.find_bone(nome)
		if b < 0:
			continue
		var cfg: Array = OSSOS[nome]
		var dir: Vector3   # do osso para o filho, no espaço do osso
		var filho := esq.find_bone(cfg[0]) if cfg[0] != "" else -1
		if filho >= 0:
			dir = (esq.get_bone_global_rest(b).affine_inverse() * esq.get_bone_global_rest(filho).origin)
		else:
			dir = Vector3.UP * cfg[1]
		var meio := dir.length() * 0.5
		var pb := PhysicalBone3D.new()
		pb.name = "Fisico_" + nome
		pb.bone_name = nome
		# mesmo arranjo do "Create Physical Skeleton" do editor: corpo no meio do osso olhando para o filho
		var cima := Vector3.UP if not Vector3.UP.cross(dir).is_zero_approx() else Vector3.BACK
		var corpo := Transform3D(Basis.looking_at(dir, cima), Vector3.ZERO)
		corpo.origin = corpo.basis * Vector3(0, 0, -meio)
		pb.body_offset = corpo
		pb.joint_offset = Transform3D(Basis(), Vector3(0, 0, meio))
		var forma := CollisionShape3D.new()
		var capsula := CapsuleShape3D.new()
		capsula.radius = cfg[2]
		capsula.height = maxf(dir.length(), cfg[2] * 2.0 + 0.01)
		forma.shape = capsula
		forma.basis = Basis(Vector3.RIGHT, PI / 2)   # a cápsula (eixo Y) deitada ao longo do −Z do corpo
		pb.add_child(forma)
		if nome == "Hips" or soltos.has(nome):
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.joint_rotation = Vector3(0, PI / 2, 0)   # eixo da torção (X da junta) ao longo do osso
			pb.set(&"joint_constraints/swing_span", cfg[3])
			pb.set(&"joint_constraints/twist_span", cfg[4])
		pb.collision_layer = CAMADA
		pb.collision_mask = MASCARA
		pb.linear_damp = 0.3
		pb.angular_damp = 3.0
		pb.friction = 0.9
		sim.add_child(pb)
	sim.physical_bones_start_simulation()
	return sim


## Empurrão nas peças: `impulsos` = {osso: Vector3 (impulso no espaço do mundo)}.
static func empurrar(sim: PhysicalBoneSimulator3D, impulsos: Dictionary) -> void:
	for pb in sim.get_children():
		if pb is PhysicalBone3D and impulsos.has(String(pb.bone_name)):
			(pb as PhysicalBone3D).apply_central_impulse(impulsos[String(pb.bone_name)])
