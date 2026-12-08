extends Node3D
# Cena TEMPORÁRIA de teste: Sacrificado e Cavaleiro lado a lado tocando os clipes do cavaleiro.
# Apagar a pasta teste_sacrificado/ depois do teste.

const CLIPES := ["idle_cavaleiro", "marcha_cavaleiro", "andar_cavaleiro", "ataque1_cavaleiro", "ataque4_cavaleiro"]
var players: Array[AnimationPlayer] = []
var sv: SubViewport
var cam: Camera3D


func _ready() -> void:
	for dados in [["res://Personagens/Inimigos/Sacrificado/sacrificado.glb", 0.6], ["res://Personagens/Protagonista/Cavaleiro/cavaleiro.glb", -0.6]]:
		var cena: Node3D = load(dados[0]).instantiate()
		add_child(cena)
		cena.position.x = dados[1]
		var ap := AnimationPlayer.new()
		cena.add_child(ap)
		ap.root_node = NodePath("..")
		for n in CLIPES:
			ap.add_animation_library(n, load("res://Animations/Cavaleiro/%s.glb" % n))
		players.append(ap)
	sv = SubViewport.new()
	sv.size = Vector2i(900, 700)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.3
	sv.add_child(cam)
	cam.current = true
	tocar(0)
	# câmera de jogo para ver rodando (F6): de frente, 3/4
	var c2 := Camera3D.new()
	add_child(c2)
	c2.look_at_from_position(Vector3(1.0, 1.2, 2.3), Vector3(0, 0.9, 0))
	c2.current = true


# Teclas 1..5 trocam o clipe (ordem de CLIPES).
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode >= KEY_1 and e.keycode < KEY_1 + CLIPES.size():
		tocar(e.keycode - KEY_1)


func tocar(i: int) -> void:
	for ap in players:
		var a := ap.get_animation(CLIPES[i] + "/Animation")
		a.loop_mode = Animation.LOOP_LINEAR
		ap.play(CLIPES[i] + "/Animation")
	print("Clipe: ", CLIPES[i])


# Os clipes de ataque/bloqueio chamam estes métodos do Player; aqui não fazem nada.
func ativar_hitbox() -> void: pass
func desativar_hitbox() -> void: pass
func abrir_deflect() -> void: pass
func fechar_deflect() -> void: pass


func posar(clipe: String, t: float) -> void:
	for ap in players:
		ap.play(clipe + "/Animation")
		ap.seek(t, true)
		ap.pause()


func capturar(clipe: String, t: float, caminho: String, dir: Vector3, alvo := Vector3(0, 0.95, 0), tamanho := 2.3) -> String:
	posar(clipe, t)
	cam.size = tamanho
	cam.look_at_from_position(alvo + dir.normalized() * 6.0, alvo)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png(caminho)
	return caminho
