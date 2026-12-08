# Inimigo.gd
class_name Inimigo
extends Personagem

enum State { IDLE, CHASING, ATTACKING, RETURNING, ATORDOADO }

@export_group("IA")
@export var detection_radius: float = 8.0
@export var attack_radius: float = 1.5
@export var chase_speed: float = 3.5         # m/s (o Player corre a 4.2)
@export var attack_damage: float = 15.0
@export var attack_cooldown: float = 1.2
@export var leash_range: float = 15.0
@export var deceleration: float = 20.0    # m/s² de frenagem ao entrar em IDLE

@export_group("Lock-on")
## Altura (m acima da origem) da barra de vida flutuante quando este inimigo é travado.
@export var altura_barra_vida: float = 2.25

@export_group("Aviso do golpe")
## Segundos entre o aviso (o inimigo brilha) e o golpe: é a deixa para o deflect.
## #insira aqui: trocar pelo telegraph da animação de ataque quando o inimigo tiver uma
@export var tempo_aviso: float = 0.55
@export var cor_aviso: Color = Color(1.0, 0.55, 0.1, 0.55)

@export_group("Postura")
## Postura que o inimigo ganha por ponto de dano levado.
@export var postura_por_dano: float = 0.5
## Postura que ganha quando o golpe dele é desviado (deflect), por ponto de dano do golpe.
@export var postura_por_deflect: float = 2.0
## Segundos atordoado depois de ter a postura quebrada.
@export var duracao_atordoado: float = 3.0
## Multiplicador do primeiro golpe levado atordoado (o "crítico" provisório; encerra o atordoamento).
## #insira aqui: ataque crítico com animação própria (item 6 do plano)
@export var multiplicador_critico: float = 3.0

var current_state: State = State.IDLE
var postura: PosturaComponent
var _aviso_restante: float = -1.0   # < 0 = sem golpe sendo preparado
var _atordoado_restante: float = 0.0
var _estado_antes_atordoado: State = State.IDLE
var _icone_atordoado: MeshInstance3D
var target: Node3D = null
var _attack_timer: float = 0.0
var _spawn_position: Vector3
var _spawn_captured: bool = false

@onready var detection_area: Area3D = $Area3D
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D

func _ready() -> void:
	detection_area.body_entered.connect(_on_body_entered)
	detection_area.body_exited.connect(_on_body_exited)
	health_component.died.connect(_on_died)
	postura = get_node_or_null(^"postura_component") as PosturaComponent
	if postura == null:
		postura = PosturaComponent.new()
		postura.name = "postura_component"
		add_child(postura)
	postura.postura_quebrada.connect(_on_postura_quebrada)
	_criar_icone_atordoado()

func _physics_process(delta: float) -> void:
	apply_gravity(delta)

	if not _spawn_captured:
		_spawn_position = global_position
		_spawn_captured = true

	match current_state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0, deceleration * delta)
			velocity.z = move_toward(velocity.z, 0, deceleration * delta)
		State.CHASING:
			_chase_target(delta)
		State.ATTACKING:
			_try_attack(delta)
		State.RETURNING:
			_return_to_spawn(delta)
		State.ATORDOADO:
			velocity.x = 0.0
			velocity.z = 0.0
			_atordoado_restante -= delta
			if _atordoado_restante <= 0.0:
				_fim_atordoado()
	# Saiu do ataque no meio do aviso (alvo fugiu, morreu, etc.): o golpe é cancelado.
	if current_state != State.ATTACKING and _aviso_restante >= 0.0:
		_limpar_aviso()

	move_and_slide()

func _chase_target(delta: float) -> void:
	if not target:
		current_state = State.IDLE
		return

	var distance_from_spawn := global_position.distance_to(_spawn_position)
	if distance_from_spawn > leash_range:
		target = null
		current_state = State.RETURNING
		return

	var distance_to_target := global_position.distance_to(target.global_position)
	if distance_to_target <= attack_radius:
		current_state = State.ATTACKING
		return

	nav_agent.target_position = target.global_position
	_move_along_path(chase_speed)

func _try_attack(delta: float) -> void:
	if not target:
		current_state = State.IDLE
		return

	var distance_from_spawn := global_position.distance_to(_spawn_position)
	if distance_from_spawn > leash_range:
		target = null
		current_state = State.RETURNING
		return

	var distance := global_position.distance_to(target.global_position)
	velocity.x = 0
	velocity.z = 0
	# Golpe já anunciado: termina mesmo que o alvo recue um pouco (dá para fugir rolando/saindo de alcance).
	if _aviso_restante >= 0.0:
		_aviso_restante -= delta
		if _aviso_restante < 0.0:
			_limpar_aviso()
			if distance <= attack_radius * 1.3:
				if target.has_method(&"receber_ataque"):
					target.receber_ataque(int(attack_damage), self)
				elif target.has_method(&"take_damage"):
					target.take_damage(int(attack_damage))
		return
	if distance > attack_radius:
		current_state = State.CHASING
		return
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_attack_timer = attack_cooldown
		_iniciar_aviso()

func _return_to_spawn(delta: float) -> void:
	var distance := global_position.distance_to(_spawn_position)
	if distance <= 0.5:
		velocity.x = 0
		velocity.z = 0
		current_state = State.IDLE
		return

	nav_agent.target_position = _spawn_position
	_move_along_path(chase_speed)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		target = body
		if current_state == State.ATORDOADO:
			_estado_antes_atordoado = State.CHASING
			return
		current_state = State.CHASING

func _move_along_path(speed: float) -> void:
	if nav_agent.is_navigation_finished():
		return
	
	var next_path_position := nav_agent.get_next_path_position()
	var direction := (next_path_position - global_position).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	
	if direction.length() > 0.01:
		look_at(Vector3(next_path_position.x, global_position.y, next_path_position.z))

func _on_body_exited(body: Node3D) -> void:
	if body == target:
		target = null
		if current_state == State.ATORDOADO:
			_estado_antes_atordoado = State.RETURNING
			return
		current_state = State.RETURNING   # antes ia pra IDLE — agora tenta voltar ao spawn de verdade

func _on_died() -> void:
	die()


## Ao levar dano: pisca branco por um instante, para o golpe ficar visível.
## #insira aqui a animação de levar golpe / o som de impacto
func take_damage(amount: int) -> void:
	if current_state == State.ATORDOADO:
		amount = int(round(amount * multiplicador_critico))
		print("%s: golpe crítico!" % name)
		super.take_damage(amount)
		_fim_atordoado()
	else:
		super.take_damage(amount)
		postura.adicionar(amount * postura_por_dano)
	print("%s levou %d de dano (vida %d/%d, postura %d/%d)" % [name, amount, health_component.health,
		health_component.max_health, postura.postura, postura.max_postura])
	_piscar()


## Chamado pelo Player quando desvia (deflect) um golpe deste inimigo.
## #insira aqui: recuo do inimigo (animação de golpe rebatido)
func sofrer_deflect(dano: float) -> void:
	postura.adicionar(dano * postura_por_deflect)
	print("%s teve o golpe desviado (postura %d/%d)" % [name, postura.postura, postura.max_postura])


# --- Postura / atordoamento -------------------------------------------------

func _on_postura_quebrada() -> void:
	print("%s: postura quebrada!" % name)
	_limpar_aviso()
	if current_state != State.ATORDOADO:
		_estado_antes_atordoado = current_state
	current_state = State.ATORDOADO
	_atordoado_restante = duracao_atordoado
	_icone_atordoado.visible = true
	# #insira aqui: animação de atordoado e som de postura quebrada


func _fim_atordoado() -> void:
	postura.zerar()
	_icone_atordoado.visible = false
	_attack_timer = attack_cooldown
	if target and _estado_antes_atordoado != State.RETURNING:
		current_state = State.CHASING
	else:
		current_state = _estado_antes_atordoado if _estado_antes_atordoado != State.ATORDOADO else State.IDLE


## Bolinha vermelha sobre a cabeça enquanto atordoado (sempre visível, de frente para a câmera).
func _criar_icone_atordoado() -> void:
	var gradiente := Gradient.new()
	# Centro vermelho com contorno escuro (fica legível até sobre o inimigo vermelho de teste).
	gradiente.offsets = PackedFloat32Array([0.0, 0.32, 0.36, 0.48, 0.5])
	gradiente.colors = PackedColorArray([Color(1, 0.2, 0.1, 1), Color(0.9, 0.0, 0.0, 1), Color(0.08, 0, 0, 1),
		Color(0.08, 0, 0, 1), Color(0, 0, 0, 0)])
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 32
	textura.height = 32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	material.albedo_texture = textura
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.render_priority = 10
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.4)
	_icone_atordoado = MeshInstance3D.new()
	_icone_atordoado.name = "IconeAtordoado"
	_icone_atordoado.mesh = quad
	_icone_atordoado.material_override = material
	_icone_atordoado.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icone_atordoado.position = Vector3.UP * (altura_barra_vida - 0.3)
	_icone_atordoado.visible = false
	add_child(_icone_atordoado)


# --- Aviso do golpe ---------------------------------------------------------

func _iniciar_aviso() -> void:
	_aviso_restante = tempo_aviso
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = cor_aviso
	for m in _malhas():
		m.material_overlay = material
	# #insira aqui: som de aviso (o "brilho" do golpe)


func _limpar_aviso() -> void:
	_aviso_restante = -1.0
	for m in _malhas():
		m.material_overlay = null


func _malhas() -> Array[MeshInstance3D]:
	var lista: Array[MeshInstance3D] = []
	for malha in find_children("*", "MeshInstance3D", true, false):
		if malha != _icone_atordoado:
			lista.append(malha as MeshInstance3D)
	return lista


func _piscar() -> void:
	var branco := StandardMaterial3D.new()
	branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	branco.albedo_color = Color(1, 1, 1, 0.8)
	branco.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for m in _malhas():
		var antes: Material = m.material_overlay
		m.material_overlay = branco
		# Tween da própria malha: se o inimigo morrer (queue_free) antes, ele some junto, sem erro.
		m.create_tween().tween_callback(_restaurar_overlay.bind(m, branco, antes)).set_delay(0.08)


## Fim do piscar: volta ao aviso do golpe, se ele ainda estiver valendo, ou a nenhum overlay.
func _restaurar_overlay(m: MeshInstance3D, branco: Material, antes: Material) -> void:
	if m.material_overlay == branco:
		m.material_overlay = antes if _aviso_restante >= 0.0 else null
