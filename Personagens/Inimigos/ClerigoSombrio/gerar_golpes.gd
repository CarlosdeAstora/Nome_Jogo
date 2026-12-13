# gerar_golpes.gd — monta a biblioteca de golpes do Clérigo Sombrio.
# Rodar com o jogo aberto pelo editor (o res:// só é gravável assim):
#   preload("res://Personagens/Inimigos/ClerigoSombrio/gerar_golpes.gd").gerar()
# Gera golpes_clerigo.tres com "golpe1".."golpe4" = o COMBO DE ATAQUE FRACO DO CAVALEIRO (ataqueN_cavaleiro.tres),
# feito com UMA MÃO (os esqueletos são humanoides compatíveis: os clipes tocam direto nele):
#   - braço esquerdo fica na pose do idle (segurando o cajado), em vez de ir ao cabo;
#   - a Espada do clérigo passa para a pega da espada do cavaleiro (relação mão↔espada do Player.tscn, com a
#     lâmina invertida: a do cavaleiro aponta para +Y, a do clérigo para −Y). Faixa de posição/rotação no nó
#     Espada; fora dos golpes (idle/andar não têm a faixa) a mistura volta à pega do idle, que é a da cena;
#   - tempos esticados por ESCALA_TEMPO (gigante = mais lento e legível);
#   - avanço do Root vira a faixa "..:velocidade_golpe" (como no Cultista), escalado pelo tamanho dele;
#   - faixa de método do cavaleiro (ativar/desativar_hitbox) vira golpe_ativar("Lamina", mult)/golpe_desativar,
#     com a mesma janela; mais ataque_aviso e ataque_emendar (nos pontos de emenda do Player).
extends RefCounted

const SAIDA := "res://Personagens/Inimigos/ClerigoSombrio/golpes_clerigo.tres"
const IDLE := "res://Animations/Clerigo/idle_clerigo.glb"
const FPS := 30.0
const ROOT := "%GeneralSkeleton:Root"
const ESCALA_TEMPO := 1.3          # 1 = mesma velocidade do Player
const ESCALA_AVANCO := 1.4         # motion_scale do esqueleto do clérigo (o do cavaleiro é 0,98)
const HITBOX := &"Lamina"
const NO_ESPADA := "Clerigo_Rig/GeneralSkeleton/MaoDireita/Espada"   # relativo ao Modelo (root_node)
const BRACO_ESQUERDO := ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"]
const SEM_OSSO := ["Tabard", "Plume"]   # ossos do cavaleiro que o clérigo não tem
const MAGIA := "res://Animations/Clerigo/magia_clerigo.glb"
const NO_MAGIA := "../MagiaPentagramas"   # relativo ao Modelo (root_node do AnimationPlayer)
const MAGIA_BRILHO := 8.0                 # quadros (MAGIA['brilho'] e ['batida'] no animar_clerigo.py)
const MAGIA_BATIDA := 34.0
# teleporte (quadros do mesmo clipe da magia): bate o cajado, pisca, some e reaparece (clerigo_sombrio.gd)
const TELEPORTE_BATIDA := 34.0
const TELEPORTE_PISCAR := 36.0
const TELEPORTE_SUMIR := 50.0
const TELEPORTE_APARECER := 60.0
# pega da espada do cavaleiro (Player.tscn, Espada sob o BoneAttachment da mão) × giro de 180° em X
const PEGA := Transform3D(Basis(Vector3(-0.42227933, 0.89781845, -0.12490727),
		Vector3(-0.893853, -0.38952428, 0.22203043), Vector3(0.15068892, 0.20540734, 0.9670058)),
		Vector3(-0.049859077, 0.06483698, 0.045471907))
# fonte, multiplicador do dano (proporção do combo do Player: 15/15/18/30) e emenda (s, tempo do Player; −1 = fim)
const GOLPES := {
	&"golpe1": {"fonte": "res://Animations/Cavaleiro/ataque1_cavaleiro.tres", "mult": 1.0, "emendar": 0.68,
			"inclinar": 35.0,    # diagonal descendente: sem curvar, a lâmina parava a 1,2 m de altura e ~1,2 m à frente
			"avanco": 2.0},      # e o passo dobrado (0,36 → 0,72 m): a ponta só chegava ~1,5 m à frente
	&"golpe2": {"fonte": "res://Animations/Cavaleiro/ataque2_cavaleiro.tres", "mult": 1.0, "emendar": 0.66},
	&"golpe3": {"fonte": "res://Animations/Cavaleiro/ataque3_cavaleiro.tres", "mult": 1.2, "emendar": 0.68,
			"inclinar": 50.0},   # horizontal: curva o tronco (graus) para a lâmina descer à altura do Player
	&"golpe4": {"fonte": "res://Animations/Cavaleiro/ataque4_cavaleiro.tres", "mult": 2.0, "emendar": -1.0},
}


static func gerar() -> String:
	var idle := ((load(IDLE) as AnimationLibrary).get_animation(&"Animation"))
	var lib := AnimationLibrary.new()
	var info := []
	for nome in GOLPES:
		var g: Dictionary = GOLPES[nome]
		# sem cache: com o jogo rodando, o Player já zerou o Root do recurso compartilhado (_extrair_root_motion)
		var a := (ResourceLoader.load(g["fonte"], "", ResourceLoader.CACHE_MODE_IGNORE) as Animation).duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_NONE
		# janelas da hitbox do cavaleiro, lidas antes de apagar a faixa de método
		var janelas := _janelas(a)
		for i in range(a.get_track_count() - 1, -1, -1):
			var caminho := str(a.track_get_path(i))
			if a.track_get_type(i) == Animation.TYPE_METHOD or SEM_OSSO.any(func(s): return caminho.contains(s)):
				a.remove_track(i)
		_esticar(a, ESCALA_TEMPO)
		_braco_do_idle(a, idle)
		if g.get("inclinar", 0.0) != 0.0 and not janelas.is_empty():
			_inclinar_tronco(a, g["inclinar"], janelas[0][0] * ESCALA_TEMPO, janelas[0][1] * ESCALA_TEMPO)
		_pega_espada(a)
		var avanco := _root_para_velocidade(a, ESCALA_AVANCO * g.get("avanco", 1.0))
		_metodo(a, 1.0 / FPS, &"ataque_aviso")
		for j in janelas:
			var args := [HITBOX] if g["mult"] == 1.0 else [HITBOX, g["mult"]]
			_metodo(a, j[0] * ESCALA_TEMPO, &"golpe_ativar", args)
			_metodo(a, j[1] * ESCALA_TEMPO, &"golpe_desativar")
		if g["emendar"] >= 0.0:
			_metodo(a, g["emendar"] * ESCALA_TEMPO, &"ataque_emendar")
		lib.add_animation(nome, a)
		info.append("%s: %.2f s, janela %s, avanço %.2f m" % [nome, a.length,
				str(janelas.map(func(j): return [snappedf(j[0] * ESCALA_TEMPO, 0.01), snappedf(j[1] * ESCALA_TEMPO, 0.01)])), avanco])
	# Magia (animar_clerigo.magia() no Blender): ergue o cajado (pentagrama acende) e bate no chão (pentagramas surgem).
	var m := ((ResourceLoader.load(MAGIA, "", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary)
			.get_animation(&"Animation").duplicate(true) as Animation)
	m.loop_mode = Animation.LOOP_NONE
	var metodos := m.add_track(Animation.TYPE_METHOD)
	m.track_set_path(metodos, NodePath(NO_MAGIA))
	m.track_insert_key(metodos, MAGIA_BRILHO / FPS, {"method": &"brilhar_cajado", "args": []})
	m.track_insert_key(metodos, MAGIA_BATIDA / FPS, {"method": &"invocar", "args": []})
	lib.add_animation(&"magia", m)
	info.append("magia: %.2f s" % m.length)
	# Teleporte (clerigo_sombrio.gd): o mesmo gesto da magia (ergue e bate o cajado no chão), sem invocar; pisca,
	# some e reaparece. Faixas no nó raiz (".." do Modelo).
	var t := ((ResourceLoader.load(MAGIA, "", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary)
			.get_animation(&"Animation").duplicate(true) as Animation)
	t.loop_mode = Animation.LOOP_NONE
	_metodo(t, TELEPORTE_BATIDA / FPS, &"teleporte_batida")
	_metodo(t, TELEPORTE_PISCAR / FPS, &"teleporte_piscar")
	_metodo(t, TELEPORTE_SUMIR / FPS, &"teleporte_sumir")
	_metodo(t, TELEPORTE_APARECER / FPS, &"teleporte_aparecer")
	lib.add_animation(&"teleporte", t)
	info.append("teleporte: %.2f s" % t.length)
	var erro := ResourceSaver.save(lib, SAIDA)
	return "%s (erro %d) %s" % [SAIDA, erro, info]


static func _janelas(a: Animation) -> Array:
	var r := []
	var liga := -1.0
	for i in a.get_track_count():
		if a.track_get_type(i) != Animation.TYPE_METHOD:
			continue
		for k in a.track_get_key_count(i):
			var m := a.method_track_get_name(i, k)
			if m == &"ativar_hitbox":
				liga = a.track_get_key_time(i, k)
			elif m == &"desativar_hitbox" and liga >= 0.0:
				r.append([liga, a.track_get_key_time(i, k)])
				liga = -1.0
	return r


## Multiplica o tempo de todas as chaves (da última para a primeira, para não trocar a ordem).
static func _esticar(a: Animation, k: float) -> void:
	for i in a.get_track_count():
		for c in range(a.track_get_key_count(i) - 1, -1, -1):
			a.track_set_key_time(i, c, a.track_get_key_time(i, c) * k)
	a.length *= k


## Braço esquerdo parado na pose do idle (quadro 0): segura o cajado enquanto a direita golpeia.
static func _braco_do_idle(a: Animation, idle: Animation) -> void:
	for osso in BRACO_ESQUERDO:
		var caminho := NodePath("%GeneralSkeleton:" + osso)
		var fonte := idle.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if fonte < 0:
			continue
		var q := idle.rotation_track_interpolate(fonte, 0.0)
		var i := a.find_track(caminho, Animation.TYPE_ROTATION_3D)
		if i < 0:
			i = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(i, caminho)
		while a.track_get_key_count(i) > 0:
			a.track_remove_key(i, 0)
		a.rotation_track_insert_key(i, 0.0, q)
		a.rotation_track_insert_key(i, a.length, q)


## Curva o tronco para a frente (graus, divididos entre Spine/Chest/UpperChest) em volta da janela de dano:
## sobe de 0 até o total entre o início e `liga`, mantém até `desliga` e volta a 0 no fim do clipe. Serve para
## o golpe horizontal do gigante passar na altura do Player (sem isso a lâmina ia a 2,0–2,3 m do chão).
## A trilha é regravada com uma chave por quadro.
static func _inclinar_tronco(a: Animation, graus: float, liga: float, desliga: float) -> void:
	for osso in ["Spine", "Chest", "UpperChest"]:
		var i := a.find_track(NodePath("%GeneralSkeleton:" + osso), Animation.TYPE_ROTATION_3D)
		if i < 0:
			continue
		var n := int(round(a.length * FPS))
		var qs := []
		for q in n + 1:
			var t := minf(q / FPS, a.length)
			var env := smoothstep(0.0, liga, t) if t < liga else (1.0 if t <= desliga \
					else 1.0 - smoothstep(desliga, a.length, t))
			qs.append([t, a.rotation_track_interpolate(i, t) * Quaternion(Vector3.RIGHT, deg_to_rad(graus / 3.0 * env))])
		while a.track_get_key_count(i) > 0:
			a.track_remove_key(i, 0)
		for k in qs:
			a.rotation_track_insert_key(i, k[0], k[1])


static func _pega_espada(a: Animation) -> void:
	var p := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(p, NodePath(NO_ESPADA))
	var r := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(r, NodePath(NO_ESPADA))
	for t in [0.0, a.length]:
		a.position_track_insert_key(p, t, PEGA.origin)
		a.rotation_track_insert_key(r, t, PEGA.basis.get_rotation_quaternion())


## Igual ao do Cultista (velocidade em degraus, um valor por quadro), com o avanço escalado pelo tamanho.
static func _root_para_velocidade(a: Animation, escala: float) -> float:
	var i := a.find_track(NodePath(ROOT), Animation.TYPE_POSITION_3D)
	if i < 0:
		return 0.0
	var p0 := a.position_track_interpolate(i, 0.0)
	var v := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(v, NodePath("..:velocidade_golpe"))
	a.value_track_set_update_mode(v, Animation.UPDATE_DISCRETE)
	var n := int(round(a.length * FPS))
	for q in n:
		var z0 := a.position_track_interpolate(i, q / FPS).z
		var z1 := a.position_track_interpolate(i, minf((q + 1) / FPS, a.length)).z
		a.track_insert_key(v, q / FPS, (z1 - z0) * FPS * escala)
	a.track_insert_key(v, a.length, 0.0)
	var total := (a.position_track_interpolate(i, a.length).z - p0.z) * escala
	for k in a.track_get_key_count(i):
		a.track_set_key_value(i, k, p0)
	return total


static func _metodo(a: Animation, t: float, metodo: StringName, args: Array = []) -> void:
	var i := -1
	for k in a.get_track_count():
		if a.track_get_type(k) == Animation.TYPE_METHOD:
			i = k
	if i < 0:
		i = a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(i, NodePath(".."))
	a.track_insert_key(i, t, {"method": metodo, "args": args})
