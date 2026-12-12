# gerar_forte.gd — clipes do ataque forte do Cavaleiro (estocada animada no Blender).
# Fonte: E:\Godot\scripts_blender\construir_estocada.py (CavaleiroFinal.blend) -> forte_carga_cavaleiro.glb e
# forte_golpe_cavaleiro.glb. Este script junta os dois na biblioteca forte_cavaleiro.tres (nomes "carga" e "golpe",
# que o Player usa) e põe as faixas de método da hitbox no golpe.
# Rodar com o jogo aberto pelo editor (o res:// só é gravável assim) e reiniciar o jogo depois:
#   preload("res://Animations/Cavaleiro/gerar_forte.gd").gerar()
# carga (0,47 s): idle -> punho no quadril direito, ponta para a frente. O Player segura a última pose.
# golpe (1,27 s): perna direita avança, estocada na altura do peito com investida de 1,5 m (trilha Root), volta à guarda.
# critico (2,07 s): estocada curta (0,6 m) que entra no inimigo atordoado, segura, e arranca a lâmina para cima.
extends RefCounted

const CARGA := "res://Animations/Cavaleiro/forte_carga_cavaleiro.glb"
const GOLPE := "res://Animations/Cavaleiro/forte_golpe_cavaleiro.glb"
const SAIDA := "res://Animations/Cavaleiro/forte_cavaleiro.tres"
# Janela da hitbox (s do clipe do golpe): a ponta chega à frente (quadro 7) até o fim da extensão segurada (quadro 15).
const HITBOX_LIGA := 0.20
const HITBOX_DESLIGA := 0.50
# Crítico (critico() no construir_estocada.py): a lâmina entra no inimigo no quadro 16 (estocada chegando à extensão)
# e sai arrancada para cima no quadro 31. Sem hitbox: o Player dá o dano direto ao alvo do crítico.
const CRITICO := "res://Animations/Cavaleiro/critico_cavaleiro.glb"
const CRITICO_PERFURA := 16.0 / 30.0
const CRITICO_ARRANCA := 31.0 / 30.0


static func gerar() -> String:
	var carga := _clipe(CARGA)
	var golpe := _clipe(GOLPE)
	_metodo(golpe, HITBOX_LIGA, &"ativar_hitbox")
	_metodo(golpe, HITBOX_DESLIGA, &"desativar_hitbox")
	var critico := _clipe(CRITICO)
	_metodo(critico, CRITICO_PERFURA, &"critico_perfurar")
	_metodo(critico, CRITICO_ARRANCA, &"critico_arrancar")
	var lib := AnimationLibrary.new()
	lib.add_animation(&"carga", carga)
	lib.add_animation(&"golpe", golpe)
	lib.add_animation(&"critico", critico)
	var erro := ResourceSaver.save(lib, SAIDA)
	return "%s (erro %d; carga %.2f s, golpe %.2f s, crítico %.2f s)" % [SAIDA, erro, carga.length, golpe.length,
			critico.length]


## Cópia do clipe "Animation" de um GLB importado como biblioteca (ignora o cache: o Player mexe nos clipes em memória).
static func _clipe(caminho: String) -> Animation:
	var lib := ResourceLoader.load(caminho, "", ResourceLoader.CACHE_MODE_IGNORE) as AnimationLibrary
	var a := lib.get_animation(&"Animation").duplicate(true) as Animation
	a.loop_mode = Animation.LOOP_NONE
	return a


static func _metodo(a: Animation, t: float, metodo: StringName) -> void:
	var i := a.add_track(Animation.TYPE_METHOD)
	a.track_set_path(i, NodePath(".."))
	a.track_insert_key(i, t, {"method": metodo, "args": []})
