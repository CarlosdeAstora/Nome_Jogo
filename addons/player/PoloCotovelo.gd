class_name PoloCotovelo
extends SkeletonModifier3D
## Fica ANTES do TwoBoneIK3D da mão esquerda: move o polo do cotovelo para o lado em que o
## cotovelo da própria animação dobra (lido da pose ainda sem IK). Assim o IK prende a mão no
## cabo sem virar o cotovelo para dentro em poses em que o polo fixo fica do lado errado (guarda).
## `peso` 0 = polo no lugar fixo original; 1 = segue a animação. O Player controla o peso.
## Sem @tool de propósito: no editor o polo não se move (e não é salvo fora do lugar).

@export var polo: Node3D
@export var ombro: String = "LeftUpperArm"
@export var cotovelo: String = "LeftLowerArm"
@export var mao: String = "LeftHand"
## Distância (m) do polo ao cotovelo, na direção da dobra.
@export var distancia: float = 0.5
@export_range(0.0, 1.0) var peso: float = 0.0

var _local_fixo: Vector3
var _guardou_fixo: bool = false


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or polo == null:
		return
	if not _guardou_fixo:
		_local_fixo = polo.position
		_guardou_fixo = true
	if peso <= 0.0:
		polo.position = _local_fixo
		return
	var pai := polo.get_parent() as Node3D
	var fixo_global: Vector3 = pai.global_transform * _local_fixo if pai else _local_fixo
	var o := sk.get_bone_global_pose(sk.find_bone(ombro)).origin
	var c := sk.get_bone_global_pose(sk.find_bone(cotovelo)).origin
	var h := sk.get_bone_global_pose(sk.find_bone(mao)).origin
	var eixo := (h - o).normalized()
	var dobra := (c - o) - eixo * (c - o).dot(eixo)
	var dinamico := fixo_global
	if dobra.length() > 0.02:  # braço quase reto: a dobra não diz nada, fica o polo fixo
		dinamico = sk.global_transform * (c + dobra.normalized() * distancia)
	polo.global_position = fixo_global.lerp(dinamico, peso)
