# gerar_morte.gd — monta o clipe da morte do Sacrificado, "cortado ao meio" (13/12/2026, pedido do Carlos).
# Rodar com o jogo aberto pelo editor:
#   preload("res://Personagens/Inimigos/Sacrificado/gerar_morte.gd").gerar()
# Gera morte_sacrificado.tres (biblioteca "morte", clipe "cortado"), para a malha Sacrificado_Cortado (metade de cima
# presa só à coluna, a de baixo só ao quadril; scripts_blender\sacrificado_cortado.py):
#   - parte da pose do Zombie_Idle (quadro 0), a mesma de quando ele está parado;
#   - METADE DE CIMA: o osso Spine se solta do quadril (faixa de posição própria), dá um tranco, escorrega para trás e
#     para a esquerda dele e cai de costas (gira ~92° em volta do eixo horizontal perpendicular à queda), quica e
#     assenta; os braços se abrem no ar e caem ao longo do corpo;
#   - METADE DE BAIXO: fica de pé um instante, os joelhos dobram (ajoelha) e tomba para a frente, de bruços, com as
#     pernas esticadas para trás;
#   - jatos de sangue (Inimigo.jorrar_sangue) no corte.
# Chaves em POSE_CIMA / POSE_BAIXO (tempo em s; posições e ângulos no espaço do esqueleto: +Z = frente, +X = esquerda
# dele, Y = cima, metros do modelo sem a escala 1,3 da cena).
extends RefCounted

const SAIDA := "res://Personagens/Inimigos/Sacrificado/morte_sacrificado.tres"
const MODELO := "res://Personagens/Inimigos/Sacrificado/sacrificado.glb"
const UAL2 := "res://Animations/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb"
const BASE := &"Zombie_Idle"
const DURACAO := 2.0
const COXA := 0.34      # comprimento da coxa e da canela no modelo (m), para ajoelhar sem os pés escorregarem
const CANELA := 0.52

# Metade de cima: deslocamento do osso Spine (m, a partir da pose base), giro da queda (graus) e quanto os braços
# já foram para a pose "abertos" (abre) ou "caídos" (cai), 0–1.
const QUEDA := Vector3(0.45, 0.0, -0.35)   # direção em que a metade de cima cai (para trás e para a esquerda dele)
const POSE_CIMA := [
	{"t": 0.00, "desloca": Vector3(0, 0, 0), "giro": 0.0, "abre": 0.0, "cai": 0.0},
	{"t": 0.12, "desloca": Vector3(0.0, 0.05, -0.02), "giro": 6.0, "abre": 0.3, "cai": 0.0},
	{"t": 0.35, "desloca": Vector3(0.08, -0.04, -0.08), "giro": 25.0, "abre": 1.0, "cai": 0.0},
	{"t": 0.58, "desloca": Vector3(0.28, -0.52, -0.24), "giro": 66.0, "abre": 0.8, "cai": 0.3},
	{"t": 0.76, "altura": 0.16, "desloca_xz": Vector2(0.45, -0.35), "giro": 104.0, "abre": 0.2, "cai": 1.0},
	{"t": 0.86, "altura": 0.22, "desloca_xz": Vector2(0.47, -0.37), "giro": 96.0, "abre": 0.0, "cai": 1.0},
	{"t": 1.00, "altura": 0.15, "desloca_xz": Vector2(0.48, -0.38), "giro": 100.0, "abre": 0.0, "cai": 1.0},
]
## Quanto a coluna curvada do zumbi (Chest, UpperChest, Neck) se endireita ao cair (0–1, vezes o "cai" da chave):
## sem isso o tronco deitado ficava com o peito e a cabeça erguidos.
const ENDIREITA := 0.85
# Metade de baixo: quadril (altura do osso Hips, avanço em Z, inclinação para a frente em graus), coxas (joelho para
# a frente, graus) e canelas (dobra para trás em relação à coxa). "pes_seguem" = os pés giram junto com o quadril.
const POSE_BAIXO := [
	{"t": 0.00, "ajoelha": 0.0, "inclina": 0.0, "altura": -1.0, "avanco": 0.0, "pes_seguem": 0.0},
	{"t": 0.35, "ajoelha": 8.0, "inclina": 4.0, "altura": -1.0, "avanco": 0.0, "pes_seguem": 0.0},
	{"t": 0.80, "ajoelha": 72.0, "inclina": 10.0, "altura": -1.0, "avanco": 0.0, "pes_seguem": 0.0},
	{"t": 1.05, "ajoelha": 70.0, "inclina": 40.0, "altura": 0.40, "avanco": 0.25, "pes_seguem": 0.3},
	{"t": 1.30, "ajoelha": 15.0, "inclina": 84.0, "altura": 0.20, "avanco": 0.34, "pes_seguem": 0.9},
	{"t": 1.40, "ajoelha": 0.0, "inclina": 97.0, "altura": 0.15, "avanco": 0.36, "pes_seguem": 1.0},
	{"t": 1.48, "ajoelha": 3.0, "inclina": 92.0, "altura": 0.18, "avanco": 0.36, "pes_seguem": 1.0},
	{"t": 1.60, "ajoelha": 0.0, "inclina": 97.0, "altura": 0.15, "avanco": 0.36, "pes_seguem": 1.0},
]
# Sangue: [tempo, osso, para_cima]
const SANGUE := [[0.03, &"Spine", true], [0.06, &"Hips", true], [0.40, &"Spine", false], [0.85, &"Hips", true]]


static func gerar() -> String:
	var cena := (load(MODELO) as PackedScene).instantiate()
	var esq := cena.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var base := ((load(UAL2) as AnimationLibrary).get_animation(BASE))
	var ms := esq.motion_scale
	var n := esq.get_bone_count()
	var loc_base: Array = []
	for b in n:
		var t := esq.get_bone_rest(b)
		var caminho := NodePath("%GeneralSkeleton:" + esq.get_bone_name(b))
		var ri := base.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if ri >= 0:
			t.basis = Basis(base.rotation_track_interpolate(ri, 0.0))
		var pi := base.find_track(caminho, Animation.TYPE_POSITION_3D)
		if pi >= 0:
			t.origin = base.position_track_interpolate(pi, 0.0) * ms
		loc_base.append(t)
	var glob_base := _globais(esq, loc_base)
	# chaves da metade de cima com altura absoluta viram deslocamento a partir da pose base
	var y_spine: float = (glob_base[esq.find_bone("Spine")] as Transform3D).origin.y
	var cima_rel := []
	for k in POSE_CIMA:
		var c: Dictionary = k.duplicate()
		if c.has("altura"):
			c["desloca"] = Vector3(c["desloca_xz"].x, c["altura"] - y_spine, c["desloca_xz"].y)
			c.erase("altura")
			c.erase("desloca_xz")
		cima_rel.append(c)
	# chaves da metade de baixo "ajoelhando" (altura −1): o quadril desce o que as pernas dobram e avança para os pés
	# não escorregarem
	var y_hips: float = (glob_base[esq.find_bone("Hips")] as Transform3D).origin.y
	var baixo_abs := []
	for k in POSE_BAIXO:
		var c: Dictionary = k.duplicate()
		if c["altura"] < 0.0:
			var aj := deg_to_rad(c["ajoelha"])
			c["altura"] = y_hips - (COXA + CANELA) * (1.0 - cos(aj))
			c["avanco"] = (CANELA - COXA) * sin(aj)
		baixo_abs.append(c)
	# tempos de todas as chaves
	var tempos := {}
	for k in POSE_CIMA:
		tempos[k["t"]] = true
	for k in POSE_BAIXO:
		tempos[k["t"]] = true
	tempos[DURACAO] = true
	var lista := tempos.keys()
	lista.sort()
	var poses := []
	for t in lista:
		poses.append(_pose(esq, loc_base, glob_base, _chave(cima_rel, t), _chave(baixo_abs, t)))
	var a := Animation.new()
	a.length = DURACAO
	a.loop_mode = Animation.LOOP_NONE
	for b in n:
		var nome := esq.get_bone_name(b)
		var r := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(r, NodePath("%GeneralSkeleton:" + nome))
		a.track_set_interpolation_type(r, Animation.INTERPOLATION_CUBIC)
		var com_posicao := nome == "Hips" or nome == "Spine"
		var p := -1
		if com_posicao:
			p = a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(p, NodePath("%GeneralSkeleton:" + nome))
			a.track_set_interpolation_type(p, Animation.INTERPOLATION_CUBIC)
		for i in lista.size():
			var t: Transform3D = poses[i][b]
			a.rotation_track_insert_key(r, lista[i], t.basis.get_rotation_quaternion())
			if p >= 0:
				a.position_track_insert_key(p, lista[i], t.origin / ms)
	var m := a.add_track(Animation.TYPE_METHOD)
	a.track_set_path(m, NodePath(".."))
	for s in SANGUE:
		a.track_insert_key(m, s[0], {"method": &"jorrar_sangue", "args": [s[1], s[2]]})
	var lib := AnimationLibrary.new()
	lib.add_animation(&"cortado", a)
	var erro := ResourceSaver.save(lib, SAIDA)
	cena.free()
	return "%s (erro %d), %d chaves, motion_scale %.3f" % [SAIDA, erro, lista.size(), ms]


## Valor de cada campo da pose no tempo t (interpolação linear entre as chaves vizinhas, com suavização).
static func _chave(chaves: Array, t: float) -> Dictionary:
	if t <= chaves[0]["t"]:
		return chaves[0]
	for i in range(1, chaves.size()):
		if t <= chaves[i]["t"]:
			var a: Dictionary = chaves[i - 1]
			var b: Dictionary = chaves[i]
			var f := smoothstep(0.0, 1.0, (t - a["t"]) / (b["t"] - a["t"]))
			var r := {}
			for c in b:
				r[c] = lerp(a[c], b[c], f)
			return r
	return chaves[-1]


static func _pose(esq: Skeleton3D, loc_base: Array, glob_base: Array, cima: Dictionary, baixo: Dictionary) -> Array:
	var loc := loc_base.duplicate()
	var hips := esq.find_bone("Hips")
	var spine := esq.find_bone("Spine")
	# --- metade de baixo ---
	var gh: Transform3D = glob_base[hips]
	var inclina := deg_to_rad(baixo["inclina"])
	var ajoelha := deg_to_rad(baixo["ajoelha"])
	var nova_h := gh
	nova_h.basis = Basis(Vector3.RIGHT, inclina) * gh.basis
	nova_h.origin.y = baixo["altura"]
	nova_h.origin.z = gh.origin.z + baixo["avanco"]
	var p_h := esq.get_bone_parent(hips)
	var pai_h: Transform3D = glob_base[p_h] if p_h >= 0 else Transform3D()
	loc[hips] = pai_h.affine_inverse() * nova_h
	var glob := _globais(esq, loc)
	for lado in ["Left", "Right"]:
		var coxa := esq.find_bone(lado + "UpperLeg")
		var canela := esq.find_bone(lado + "LowerLeg")
		var pe := esq.find_bone(lado + "Foot")
		_girar_global(esq, loc, coxa, Basis(Vector3.RIGHT, -ajoelha))
		_girar_global(esq, loc, canela, Basis(Vector3.RIGHT, 2.0 * ajoelha))
		# pé: na orientação da pose base (plantado) ou girando junto com o quadril (tombou)
		glob = _globais(esq, loc)
		var alvo_pe: Basis = (glob_base[pe] as Transform3D).basis
		alvo_pe = Basis(Vector3.RIGHT, inclina * baixo["pes_seguem"]) * alvo_pe
		var g_pe: Transform3D = glob[pe]
		g_pe.basis = alvo_pe
		loc[pe] = (glob[esq.get_bone_parent(pe)] as Transform3D).affine_inverse() * g_pe
		# deitado de bruços: a perna do zumbi (dobrada e com um pé à frente) estica, senão o joelho entrava no chão
		for b in [coxa, canela, pe]:
			var t: Transform3D = loc[b]
			var reto := esq.get_bone_rest(b).basis.get_rotation_quaternion()
			t.basis = Basis(t.basis.get_rotation_quaternion().slerp(reto, ENDIREITA * baixo["pes_seguem"]))
			loc[b] = t
	# --- metade de cima ---
	glob = _globais(esq, loc)
	var gs: Transform3D = glob_base[spine]
	var dir := QUEDA.normalized()
	var eixo := Vector3.UP.cross(dir).normalized()
	var giro := Basis(eixo, deg_to_rad(cima["giro"]))
	var nova_s := Transform3D(giro * gs.basis, gs.origin + cima["desloca"])
	loc[spine] = (glob[hips] as Transform3D).affine_inverse() * nova_s
	for nome in ["Chest", "UpperChest", "Neck"]:
		var b := esq.find_bone(nome)
		var t: Transform3D = loc[b]
		var reto := esq.get_bone_rest(b).basis.get_rotation_quaternion()
		t.basis = Basis(t.basis.get_rotation_quaternion().slerp(reto, ENDIREITA * cima["cai"]))
		loc[b] = t
	# braços: abertos (para os lados e um pouco para cima) ou caídos ao longo do corpo, no referencial do tronco
	for lado in ["Left", "Right"]:
		var s := 1.0 if lado == "Left" else -1.0
		var braco := esq.find_bone(lado + "UpperArm")
		glob = _globais(esq, loc)
		var g: Transform3D = glob[braco]
		var atual := g.basis.y.normalized()
		var aberto := giro * Vector3(s * 0.8, 0.45, 0.2).normalized()
		var caido := giro * Vector3(s * 0.4, -0.9, -0.1).normalized()
		var alvo := atual
		if cima["abre"] > 0.0:
			alvo = atual.slerp(aberto, cima["abre"])
		if cima["cai"] > 0.0:
			alvo = alvo.slerp(caido, cima["cai"])
		if not alvo.is_equal_approx(atual):
			var q := Quaternion(atual, alvo.normalized())
			_girar_global(esq, loc, braco, Basis(q))
	return loc


## Gira o osso `b` no espaço do esqueleto (em volta da própria origem), mantendo os filhos presos a ele.
static func _girar_global(esq: Skeleton3D, loc: Array, b: int, r: Basis) -> void:
	var glob := _globais(esq, loc)
	var g: Transform3D = glob[b]
	g.basis = r * g.basis
	var p := esq.get_bone_parent(b)
	var pai: Transform3D = glob[p] if p >= 0 else Transform3D()
	loc[b] = pai.affine_inverse() * g


static func _globais(esq: Skeleton3D, loc: Array) -> Array:
	var g := []
	g.resize(loc.size())
	for b in loc.size():
		var p := esq.get_bone_parent(b)
		g[b] = (g[p] as Transform3D) * (loc[b] as Transform3D) if p >= 0 else loc[b]
	return g
