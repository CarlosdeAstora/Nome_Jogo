# gerar_golpes.gd — monta a biblioteca de golpes do Cultista de Moloch a partir dos clipes feitos no Blender
# (scripts_blender\golpes_moloch.py → Animations/Moloch/golpe_*_moloch.glb).
# Rodar com o jogo aberto pelo editor (o res:// só é gravável assim):
#   preload("res://Personagens/Inimigos/CultistaMoloch/gerar_golpes.gd").gerar()
# Gera golpes_moloch.tres com "horizontal", "overhead", "bote" e "giratorio":
#   - o avanço do corpo (trilha do osso Root, root motion do Blender) vira a faixa de valor "..:velocidade_golpe"
#     (m/s, para a frente) e o Root fica parado: o inimigo.gd move o corpo e os pés plantados continuam no lugar;
#   - faixas de método (alvo ".." = o Inimigo): ataque_aviso, golpe_ativar("Lamina") / golpe_desativar (janela de
#     dano da lâmina do machado) e ataque_emendar (só no horizontal: a IA decide se emenda o overhead).
# Tempos em QUADROS do Blender (30 fps).
extends RefCounted

const SAIDA := "res://Personagens/Inimigos/CultistaMoloch/golpes_moloch.tres"
const FPS := 30.0
const ROOT := "%GeneralSkeleton:Root"
const AVISO := 1                  # quadro 1 (chave em 0,0 não é chamada no play())
# lâmina passa pela frente dele entre os quadros 21 e 25 (a 1,4 m de altura); antes disso está atrás/ao lado
const GOLPES := {
	&"horizontal": {"fonte": "res://Animations/Moloch/golpe_horizontal_moloch.glb", "liga": 21, "desliga": 27,
			"emendar": 32, "rastreio": [[0, 18, 150.0]]},
	# lâmina desce da frente/alto (q 25) até cravar no chão (q 28); fica ligada até o rebote (q 30)
	&"overhead": {"fonte": "res://Animations/Moloch/golpe_overhead_moloch.glb", "liga": 25, "desliga": 30,
			"emendar": -1, "rastreio": [[0, 21, 150.0]]},
	# bote: salta (q 17–28) e cai com o overhead; a lâmina desce do alto à frente no fim do salto (q 25) até o chão
	&"bote": {"fonte": "res://Animations/Moloch/golpe_bote_moloch.glb", "liga": 25, "desliga": 30,
			"emendar": -1, "rastreio": [[0, 15, 180.0], [15, 22, 60.0]]},
	# combo giratório: 4 voltas (giro do corpo inteiro na trilha do Root, 20°/quadro; a lâmina passa pela frente
	# aos 90° de cada volta) + overhead final. Uma janela por volta, de 0° a ~340° do giro (acerta até 1× por
	# volta), e a do overhead (lâmina no chão em q 104) com dano ×2. [liga, desliga, multiplicador do dano]
	&"giratorio": {"fonte": "res://Animations/Moloch/golpe_giratorio_moloch.glb", "emendar": -1, "desenrolar": true,
			"janelas": [[20, 37, 1.0], [38, 55, 1.0], [56, 73, 1.0], [74, 90, 1.0], [101, 106, 2.0]],
			"rastreio": [[0, 18, 150.0], [18, 90, 60.0], [90, 99, 240.0]]},
	# cuspir fogo pela boca do ventre (ardiloso): solta a mão esquerda (q 1), agacha e torce para a direita; o brilho
	# do aviso (+ caveira e som do ardiloso) sai quando termina de agachar (q 20, "aviso"); pausa inspirando e cospe
	# varrendo da direita para a esquerda (q 39–79) e volta a pegar o cabo (q 85). O som do fogo começa 13 q antes do
	# jato (q 26), para o pico do arquivo cair no jato. Sem janela da lâmina: o dano é da hitbox Chamas
	# (cultista_moloch.gd), em ticks. (13/12/2026: pausa agachado +15 q a pedido do Carlos; era aviso 12, jato 24–64.)
	&"fogo": {"fonte": "res://Animations/Moloch/golpe_fogo_moloch.glb", "emendar": -1, "janelas": [], "aviso": 20,
			"eventos": [[1, &"mao_soltar"], [26, &"fogo_som"], [39, &"fogo_cuspir"], [79, &"fogo_parar"], [85, &"mao_pegar"]], "rastreio": [[0, 37, 120.0]]},
}
# "rastreio": [quadro inicial, quadro final, graus/s] em que o corpo vira para o alvo durante o golpe (faixa
# "..:rastreio" do Inimigo). Forte na preparação, 0 pouco antes da lâmina ligar (rolar para o lado ainda funciona);
# no giratório, devagar nas voltas (o avanço segue o alvo) e forte antes do overhead final.
const HITBOX := &"Lamina"


static func gerar() -> String:
	var lib := AnimationLibrary.new()
	var info := []
	for nome in GOLPES:
		var g: Dictionary = GOLPES[nome]
		var a := ((load(g["fonte"]) as AnimationLibrary).get_animation(&"Animation")).duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_NONE
		var avanco := _root_para_velocidade(a)
		if g.get("desenrolar", false):
			info.append("%s: giro do Root desenrolado, erro máx. %.2f°" % [nome, _desenrolar_giro(a)])
		_metodo(a, g.get("aviso", AVISO) / FPS, &"ataque_aviso")
		var janelas: Array = g.get("janelas", [[g.get("liga"), g.get("desliga"), 1.0]])
		for j in janelas:
			var args := [HITBOX] if j[2] == 1.0 else [HITBOX, j[2]]
			_metodo(a, j[0] / FPS, &"golpe_ativar", args)
			_metodo(a, j[1] / FPS, &"golpe_desativar")
		for ev in g.get("eventos", []):
			_metodo(a, ev[0] / FPS, ev[1])
		_rastreio(a, g.get("rastreio", []))
		if g["emendar"] >= 0:
			_metodo(a, g["emendar"] / FPS, &"ataque_emendar")
		lib.add_animation(nome, a)
		info.append("%s: %.2f s, avanço %.3f m" % [nome, a.length, avanco])
	var erro := ResourceSaver.save(lib, SAIDA)
	return "%s (erro %d) %s" % [SAIDA, erro, info]


## Tira o avanço da trilha do Root (fica na pose do primeiro quadro) e cria a faixa "..:velocidade_golpe" em
## DEGRAUS (UPDATE_DISCRETE): em cada quadro, a velocidade média até o próximo, lida da trilha interpolada (a
## importação deixa poucas chaves no Root; interpolar a velocidade entre elas inflava o avanço ~2×). O esqueleto
## está girado 180° no Modelo, então +Z do esqueleto = para a frente do corpo. Devolve o avanço total (m).
static func _root_para_velocidade(a: Animation) -> float:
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
		a.track_insert_key(v, q / FPS, (z1 - z0) * FPS)
	a.track_insert_key(v, a.length, 0.0)
	var total := a.position_track_interpolate(i, a.length).z - p0.z
	for k in a.track_get_key_count(i):
		a.track_set_key_value(i, k, p0)
	return total


## Giro do corpo inteiro (trilha de rotação do Root, em torno do Y): a importação enxuga as chaves (no giratório,
## uma a cada 9 quadros = meia volta) e o slerp entre elas escolhia o caminho curto, girando ao contrário. Aqui o
## ângulo de cada chave é "desenrolado" (entre duas chaves vale a volta cuja velocidade é a mais próxima da do
## trecho anterior) e a trilha é regravada com uma chave por quadro (passos < 180°). Devolve o maior erro (graus)
## entre a rotação reconstruída e as chaves originais (deve ser ~0: o Root só gira em torno do Y).
static func _desenrolar_giro(a: Animation) -> float:
	var i := a.find_track(NodePath(ROOT), Animation.TYPE_ROTATION_3D)
	if i < 0:
		return -1.0
	var tempos: Array[float] = []
	var angs: Array[float] = []
	var erro := 0.0
	var taxa := 0.0
	for k in a.track_get_key_count(i):
		var q: Quaternion = a.track_get_key_value(i, k)
		var fr := Basis(q) * Vector3(0, 0, 1)
		var ang := atan2(fr.x, fr.z)
		erro = maxf(erro, rad_to_deg(q.angle_to(Quaternion(Vector3.UP, ang))))
		var t := a.track_get_key_time(i, k)
		if k > 0:
			var dt := t - tempos[-1]
			var d := wrapf(ang - fmod(angs[-1], TAU), -PI, PI)
			var melhor := d
			for c in [d - TAU, d + TAU]:
				if absf(c / dt - taxa) < absf(melhor / dt - taxa):
					melhor = c
			taxa = melhor / dt
			ang = angs[-1] + melhor
		tempos.append(t)
		angs.append(ang)
	while a.track_get_key_count(i) > 0:
		a.track_remove_key(i, 0)
	var n := int(round(a.length * FPS))
	var j := 0
	for q in n + 1:
		var t := minf(q / FPS, a.length)
		while j < tempos.size() - 2 and tempos[j + 1] < t:
			j += 1
		var s := clampf((t - tempos[j]) / maxf(tempos[j + 1] - tempos[j], 1e-6), 0.0, 1.0)
		a.rotation_track_insert_key(i, t, Quaternion(Vector3.UP, lerpf(angs[j], angs[j + 1], s)))
	return erro


## Faixa de valor "..:rastreio" em degraus: cada janela [q0, q1, graus/s] liga em q0 e zera em q1.
static func _rastreio(a: Animation, janelas: Array) -> void:
	if janelas.is_empty():
		return
	var i := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(i, NodePath("..:rastreio"))
	a.value_track_set_update_mode(i, Animation.UPDATE_DISCRETE)
	a.track_insert_key(i, 0.0, 0.0)
	for j in janelas:
		a.track_insert_key(i, j[1] / FPS, 0.0)
	for j in janelas:   # depois dos zeros: numa janela colada na anterior, o início vence o fim da outra
		# chave em 0,0 não é aplicada no play() (como a de método): começa no quadro 1
		a.track_insert_key(i, maxf(j[0], 1) / FPS, float(j[2]))


static func _metodo(a: Animation, t: float, metodo: StringName, args: Array = []) -> void:
	var i := -1
	for k in a.get_track_count():
		if a.track_get_type(k) == Animation.TYPE_METHOD:
			i = k
	if i < 0:
		i = a.add_track(Animation.TYPE_METHOD)
		a.track_set_path(i, NodePath(".."))
	a.track_insert_key(i, t, {"method": metodo, "args": args})
