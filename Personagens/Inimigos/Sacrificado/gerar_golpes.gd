# gerar_golpes.gd — monta a biblioteca de golpes do Sacrificado a partir do Zombie_Scratch (UAL2).
# Rodar com o jogo aberto pelo editor (o res:// só é gravável assim):
#   preload("res://Personagens/Inimigos/Sacrificado/gerar_golpes.gd").gerar()
# Gera golpes_sacrificado.tres com:
#   golpe1 = Zombie_Scratch inteiro (garra DIREITA, de cima para baixo)
#   golpe2 = Zombie_Scratch espelhado (garra ESQUERDA), começando em CORTE_GOLPE2 s (preparo mais curto)
# e as faixas de método (alvo ".." = o Inimigo, pois o AnimationPlayer tem root_node no Modelo):
#   ataque_aviso    início do preparo (brilho laranja)
#   golpe_ativar("GarraDireita"/"GarraEsquerda") e golpe_desativar: janela de dano da hitbox da garra,
#                   em volta do ponto de impacto (IMPACTO - JANELA_ANTES .. IMPACTO + JANELA_DEPOIS)
#   ataque_emendar  só no golpe1, depois do impacto: a IA decide se emenda o golpe2
extends RefCounted

const UAL2 := "res://Animations/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb"
const SAIDA := "res://Personagens/Inimigos/Sacrificado/golpes_sacrificado.tres"
const CLIPE := "Zombie_Scratch"
const CORTE_GOLPE2 := 0.15        # s cortados do início do golpe2 (preparo mais curto que o do golpe1)
# Pausa no ápice (legibilidade, sem brilho): o fim da subida da garra (atrás da cabeça) é esticado em PAUSA s;
# o braço segue subindo devagar e então desce rápido. Tempos do clipe original.
const APICE_INICIO := 0.42
const APICE_FIM := 0.51
const PAUSA := 0.10
const IMPACTO := 0.62             # s no clipe original: garra na altura do peito, ~1 m à frente (alcance máximo)
const JANELA_ANTES := 0.07       # liga a 0,55 s: antes disso a garra está atrás e acima dele (acertaria quem está atrás)
const JANELA_DEPOIS := 0.08      # desliga a 0,70 s: a garra já passou para o lado oposto, perto do chão
# Avanço do corpo na descida (faixa de valor "..:velocidade_golpe"): AVANCO m entre AVANCO_INICIO e AVANCO_FIM
# (tempos do clipe original), velocidade em triângulo (0 -> pico -> 0). O balanço do tronco já leva a garra ~0,45 m
# para a frente; AVANCO 0,45 dobra o alcance (sem passo no clipe: os pés escorregam um pouco).
const AVANCO := 0.90             # bote (0,45 era sutil demais)
const AVANCO_INICIO := 0.45       # já na pausa do ápice: a maior parte do bote vem antes do acerto
const AVANCO_FIM := 0.72
const EMENDAR := 0.80             # s no golpe1: fim da descida, começa a recuperação
const AVISO := 0.03               # chave em 0,0 não é chamada quando o clipe começa (play)


static func gerar() -> String:
	var orig: Animation = (load(UAL2) as AnimationLibrary).get_animation(CLIPE)
	var base := _esticar(orig, APICE_INICIO, APICE_FIM, APICE_FIM - APICE_INICIO + PAUSA)
	var g1 := base.duplicate(true) as Animation
	g1.loop_mode = Animation.LOOP_NONE
	_metodo(g1, AVISO, &"ataque_aviso")
	_metodo(g1, _t(IMPACTO - JANELA_ANTES), &"golpe_ativar", [&"GarraDireita"])
	_metodo(g1, _t(IMPACTO + JANELA_DEPOIS), &"golpe_desativar")
	_metodo(g1, _t(EMENDAR), &"ataque_emendar")
	_avanco(g1, 0.0)
	var g2 := _cortar(espelhar(base), CORTE_GOLPE2)
	g2.loop_mode = Animation.LOOP_NONE
	_metodo(g2, AVISO, &"ataque_aviso")
	_metodo(g2, _t(IMPACTO - JANELA_ANTES) - CORTE_GOLPE2, &"golpe_ativar", [&"GarraEsquerda"])
	_metodo(g2, _t(IMPACTO + JANELA_DEPOIS) - CORTE_GOLPE2, &"golpe_desativar")
	_avanco(g2, CORTE_GOLPE2)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"golpe1", g1)
	lib.add_animation(&"golpe2", g2)
	var erro := ResourceSaver.save(lib, SAIDA)
	return "%s (erro %d)" % [SAIDA, erro]


## Tempo do clipe original -> tempo depois da pausa no ápice.
static func _t(t: float) -> float:
	if t <= APICE_INICIO:
		return t
	if t >= APICE_FIM:
		return t + PAUSA
	return APICE_INICIO + (t - APICE_INICIO) * (APICE_FIM - APICE_INICIO + PAUSA) / (APICE_FIM - APICE_INICIO)


## Cópia com o trecho [ini, fim] esticado para durar `nova` s (o resto só é deslocado).
## Chaves interpoladas nas bordas preservam a pose; o trecho vira câmera lenta, não congela.
static func _esticar(origem: Animation, ini: float, fim: float, nova: float) -> Animation:
	var a := Animation.new()
	var extra := nova - (fim - ini)
	a.length = origem.length + extra
	for i in origem.get_track_count():
		var tipo := origem.track_get_type(i)
		if tipo != Animation.TYPE_ROTATION_3D and tipo != Animation.TYPE_POSITION_3D and tipo != Animation.TYPE_SCALE_3D:
			continue
		var j := a.add_track(tipo)
		a.track_set_path(j, origem.track_get_path(i))
		a.track_set_interpolation_type(j, origem.track_get_interpolation_type(i))
		var tempos: Array[float] = [ini, fim]
		for k in origem.track_get_key_count(i):
			tempos.append(origem.track_get_key_time(i, k))
		tempos.sort()
		var ultimo := -1.0
		for t in tempos:
			if t - ultimo < 0.0001:
				continue
			ultimo = t
			var v
			match tipo:
				Animation.TYPE_ROTATION_3D: v = origem.rotation_track_interpolate(i, t)
				Animation.TYPE_POSITION_3D: v = origem.position_track_interpolate(i, t)
				_: v = origem.scale_track_interpolate(i, t)
			var novo_t := t
			if t >= fim:
				novo_t = t + extra
			elif t > ini:
				novo_t = ini + (t - ini) * nova / (fim - ini)
			a.track_insert_key(j, novo_t, v)
	return a

## Faixa de valor da velocidade de avanço (m/s), em triângulo com área AVANCO. `corte` = s tirados do início.
static func _avanco(a: Animation, corte: float) -> void:
	var ini := _t(AVANCO_INICIO) - corte
	var fim := _t(AVANCO_FIM) - corte
	var pico := 2.0 * AVANCO / (fim - ini)
	var i := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(i, NodePath("..:velocidade_golpe"))
	a.value_track_set_update_mode(i, Animation.UPDATE_CONTINUOUS)
	a.track_set_interpolation_type(i, Animation.INTERPOLATION_LINEAR)
	a.track_insert_key(i, 0.0, 0.0)
	a.track_insert_key(i, ini, 0.0)
	a.track_insert_key(i, (ini + fim) / 2.0, pico)
	a.track_insert_key(i, fim, 0.0)


static func _metodo(a: Animation, t: float, metodo: StringName, args: Array = []) -> void:
	var i := -1
	for k in a.get_track_count():
		if a.track_get_type(k) == Animation.TYPE_METHOD:
			i = k
	if i < 0:
		i = a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(i, NodePath(".."))
	a.track_insert_key(i, t, {"method": metodo, "args": args})


## Cópia espelhada (esquerda <-> direita) de um clipe humanoide retargetado (%GeneralSkeleton:Osso).
## Conferido no Sacrificado: a mão espelhada fica a <= 2 cm do reflexo exato da original.
static func espelhar(origem: Animation) -> Animation:
	var a := origem.duplicate(true) as Animation
	for i in a.get_track_count():
		var caminho := str(a.track_get_path(i))
		if caminho.contains(":Left"):
			a.track_set_path(i, NodePath(caminho.replace(":Left", ":Right")))
		elif caminho.contains(":Right"):
			a.track_set_path(i, NodePath(caminho.replace(":Right", ":Left")))
		for k in a.track_get_key_count(i):
			var v = a.track_get_key_value(i, k)
			match a.track_get_type(i):
				Animation.TYPE_ROTATION_3D:
					var q: Quaternion = v
					a.track_set_key_value(i, k, Quaternion(q.x, -q.y, -q.z, q.w))
				Animation.TYPE_POSITION_3D:
					var p: Vector3 = v
					a.track_set_key_value(i, k, Vector3(-p.x, p.y, p.z))
	return a


## Novo clipe começando em `inicio` s do original (chave interpolada no 0, demais deslocadas).
static func _cortar(origem: Animation, inicio: float) -> Animation:
	var a := Animation.new()
	a.length = origem.length - inicio
	for i in origem.get_track_count():
		var tipo := origem.track_get_type(i)
		if tipo != Animation.TYPE_ROTATION_3D and tipo != Animation.TYPE_POSITION_3D and tipo != Animation.TYPE_SCALE_3D:
			continue
		var j := a.add_track(tipo)
		a.track_set_path(j, origem.track_get_path(i))
		a.track_set_interpolation_type(j, origem.track_get_interpolation_type(i))
		var v0
		match tipo:
			Animation.TYPE_ROTATION_3D: v0 = origem.rotation_track_interpolate(i, inicio)
			Animation.TYPE_POSITION_3D: v0 = origem.position_track_interpolate(i, inicio)
			_: v0 = origem.scale_track_interpolate(i, inicio)
		a.track_insert_key(j, 0.0, v0)
		for k in origem.track_get_key_count(i):
			var t := origem.track_get_key_time(i, k)
			if t > inicio + 0.0001:
				a.track_insert_key(j, t - inicio, origem.track_get_key_value(i, k))
	return a
