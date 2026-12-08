@tool
class_name MaoNoCabo
extends SkeletonModifier3D
## Gira um osso (a mão) para a orientação de um nó-alvo. Roda depois do IK de posição
## (fique abaixo do TwoBoneIK3D na árvore). Use `influence` para soltar a mão em golpes.

@export var osso: String = "LeftHand"
@export var alvo: Node3D


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or alvo == null:
		return
	var i := sk.find_bone(osso)
	if i < 0:
		return
	var pose := sk.get_bone_global_pose(i)
	var alvo_local := sk.global_transform.affine_inverse() * alvo.global_transform
	pose.basis = alvo_local.basis.orthonormalized()
	sk.set_bone_global_pose(i, pose)
