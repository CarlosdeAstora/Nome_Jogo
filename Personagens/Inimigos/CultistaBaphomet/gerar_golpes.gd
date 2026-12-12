# gerar_golpes.gd — monta a biblioteca de golpes do Cultista de Baphomet a partir dos clipes do Blender
# (scripts_blender\animar_baphomet.py). Rodar com o jogo aberto pelo editor (o res:// só é gravável assim):
#   preload("res://Personagens/Inimigos/CultistaBaphomet/gerar_golpes.gd").gerar()
# Gera golpes_baphomet.tres com:
#   golpe   paulada com o incensário (referência: garra do Sacrificado): aviso, janela da hitbox "Incenso" e bote
#           (faixa "..:velocidade_golpe" em triângulo, como no Sacrificado);
#   bola    aponta o cajado: brilhar_cajado e lancar_bola;
#   bencao  ergue o cajado, balança o incensário e crava o cajado: brilhar_cajado(true) e abencoar;
#   flinch  tranco para trás (sem faixas).
# Tempos em quadros (30 fps), os mesmos do animar_baphomet.py.
extends RefCounted

const SAIDA := "res://Personagens/Inimigos/CultistaBaphomet/golpes_baphomet.tres"
const PASTA := "res://Animations/Baphomet/"
const FPS := 30.0
const HITBOX := &"Incenso"
const AVISO := 0.03                 # chave em 0,0 não é chamada no play()
# paulada (GOLPE no animar_baphomet.py): ápice q12–18, impacto q21, segue até q24
const GOLPE_LIGA := 19.0
const GOLPE_DESLIGA := 25.0
const AVANCO := 0.9                 # m de bote (como a garra do Sacrificado)
const AVANCO_INICIO := 13.0
const AVANCO_FIM := 23.0
# bola de fogo (MAGIA_BOLA)
const BOLA_BRILHO := 6.0
const BOLA_DISPARO := 20.0
# bênção (MAGIA_BENCAO)
const BENCAO_BRILHO := 10.0
const BENCAO := 42.0


static func gerar() -> String:
	var lib := AnimationLibrary.new()
	var g := _clipe("golpe_baphomet")
	_metodo(g, AVISO, &"ataque_aviso")
	_metodo(g, GOLPE_LIGA / FPS, &"golpe_ativar", [HITBOX])
	_metodo(g, GOLPE_DESLIGA / FPS, &"golpe_desativar")
	_avanco(g, AVANCO_INICIO / FPS, AVANCO_FIM / FPS, AVANCO)
	lib.add_animation(&"golpe", g)
	var b := _clipe("bola_baphomet")
	_metodo(b, AVISO, &"ataque_aviso")
	_metodo(b, BOLA_BRILHO / FPS, &"brilhar_cajado")
	_metodo(b, BOLA_DISPARO / FPS, &"lancar_bola")
	lib.add_animation(&"bola", b)
	var e := _clipe("bencao_baphomet")
	_metodo(e, AVISO, &"ataque_aviso")
	_metodo(e, BENCAO_BRILHO / FPS, &"brilhar_cajado", [true])
	_metodo(e, BENCAO / FPS, &"abencoar")
	lib.add_animation(&"bencao", e)
	lib.add_animation(&"flinch", _clipe("flinch_baphomet"))
	var erro := ResourceSaver.save(lib, SAIDA)
	return "%s (erro %d): golpe %.2f s, bola %.2f s, bencao %.2f s, flinch %.2f s" % [SAIDA, erro, g.length,
			b.length, e.length, lib.get_animation(&"flinch").length]


static func _clipe(nome: String) -> Animation:
	var a := ((ResourceLoader.load(PASTA + nome + ".glb", "", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary)
			.get_animation(&"Animation").duplicate(true) as Animation)
	a.loop_mode = Animation.LOOP_NONE
	return a


## Faixa de valor da velocidade de avanço (m/s), em triângulo com área `total`.
static func _avanco(a: Animation, ini: float, fim: float, total: float) -> void:
	var pico := 2.0 * total / (fim - ini)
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
