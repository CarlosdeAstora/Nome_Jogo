# Player.gd
# Controle em terceira pessoa no estilo soulslike:
# a câmera orbita livre com o mouse e o cavaleiro vira o corpo na direção em que anda.
class_name Player
extends Personagem

signal stamina_changed(atual: float, maxima: float)
signal stamina_depleted
signal stamina_full
## Golpe desviado na janela do deflect (gancho para Fervor / dano de postura no inimigo).
signal deflect_realizado(dano: float)
## Golpe aparado pela guarda (passou dano_recebido).
signal golpe_bloqueado(dano: float, dano_recebido: float)
## Guarda rompida por falta de stamina.
signal guarda_quebrada
## Um pé pousou (0 = esquerdo, 1 = direito) e tocou o passo do conjunto dado (lento/marcha/corrida).
signal passo_dado(pe: int, conjunto: StringName)

## Velocidade (m/s) em que cada animação foi gravada, medida pelo deslocamento do quadril.
## O BlendSpace1D "Locomocao" do AnimationTree usa estes mesmos valores como pontos.
const VEL_ANIM_ANDAR := 1.06
const VEL_ANIM_CORRER := 4.18
## Caminhada com a espada no ombro (UAL1 Walk adaptado), medida pelo pé de apoio.
const VEL_ANIM_MARCHA := 0.92
## Posições no BlendSpace1D "blend" da Locomocao (eixo de andadura, não de velocidade):
## andar lento -1, parado 0, caminhada com espada no ombro 1, corrida 2.
const BLEND_ANDAR := -1.0
const BLEND_MARCHA := 1.0
const BLEND_CORRER := 2.0

## Animações de locomoção. As do Mixamo andam para a frente sozinhas (não são "in place");
## no _ready o deslocamento do quadril é removido para que só o código mova o personagem.
const ANIMS_LOCOMOCAO: Array[StringName] = [
	&"idle_cavaleiro/Animation",
	&"andar_cavaleiro/Animation",
	&"correr_cavaleiro/Animation",
	&"great sword walk back/mixamo_com",
	&"great sword strafe left slow/mixamo_com",
	&"great sword strafe right slow/mixamo_com",
]
## Velocidades naturais (m/s, avanço do quadril / duração) dos clipes do lock-on; frente = VEL_ANIM_ANDAR.
const VEL_ANIM_TRAS := 1.0
const VEL_ANIM_ESQUERDA := 1.15
const VEL_ANIM_DIREITA := 1.24
const PARAM_TRAVADO := &"parameters/Locomocao/travado/blend_position"
const PARAM_PESO_TRAVADO := &"parameters/Locomocao/lock/blend_amount"
## Blend2 filtrado (Spine para cima): tronco e braços do idle sobre as pernas das caminhadas.
const PARAM_PESO_TRONCO := &"parameters/Locomocao/tronco/blend_amount"
const TRILHA_QUADRIL := ^"%GeneralSkeleton:Hips"

const PARAM_BLEND := &"parameters/Locomocao/blend/blend_position"
const PARAM_ESCALA := &"parameters/Locomocao/velocidade/scale"
const PARAM_PLAYBACK := &"parameters/playback"
const ESTADO_ROLAMENTO := &"Rolamento"
const ESTADO_ROLAMENTO_2 := &"Rolamento2"

## Combo de ataque fraco: estados do AnimationTree e clipes, na ordem dos golpes.
## Depois do último golpe o combo recomeça no primeiro.
const ESTADOS_ATAQUE: Array[StringName] = [&"Ataque1", &"Ataque2", &"Ataque3", &"Ataque4"]
## Fases da guarda: deflect (apertou), guarda (segurando), recuperação (soltou).
enum Guarda { NENHUMA, DEFLECT, GUARDA, RECUPERACAO }
const ESTADO_DEFLECT := &"Deflect"
const ESTADO_GUARDA := &"Guarda"
const ESTADO_RECUPERACAO_GUARDA := &"RecuperacaoGuarda"
const ANIM_DEFLECT := &"bloqueio1_cavaleiro/Animation"
const ANIM_RECUPERACAO_GUARDA := &"bloqueio3_cavaleiro/Animation"
## Trecho da lâmina (m a partir do cabo, Y local da Espada) onde as faíscas podem nascer.
const FAISCA_LAMINA_MIN := 0.3
const FAISCA_LAMINA_MAX := 1.2
## Sons de aço sintetizados (E:\Godot\scripts_audio\sintetizar_aco.py). Trocar por amostras = trocar os arquivos.
const SONS_DEFLECT: Array[AudioStream] = [preload("res://Audio/SFX/deflect_1.wav"),
	preload("res://Audio/SFX/deflect_2.wav"), preload("res://Audio/SFX/deflect_3.wav")]
const SONS_BLOQUEIO: Array[AudioStream] = [preload("res://Audio/SFX/bloqueio_1.wav"),
	preload("res://Audio/SFX/bloqueio_2.wav"), preload("res://Audio/SFX/bloqueio_3.wav")]
const ANIMS_ATAQUE: Array[StringName] = [
	&"ataque1_cavaleiro/Animation",
	&"ataque2_cavaleiro/Animation",
	&"ataque3_cavaleiro/Animation",
	&"ataque4_cavaleiro/Animation",
]
## Nos golpes o avanço do corpo está no osso Root (root motion); o código lê e aplica.
const TRILHA_RAIZ := ^"%GeneralSkeleton:Root"

## Perfil de velocidade do rolamento (fração da duração): velocidade cheia até
## ROLAMENTO_FREIA_INICIO e parada total em ROLAMENTO_FREIA_FIM (quando ele se levanta).
const ROLAMENTO_FREIA_INICIO := 0.5
const ROLAMENTO_FREIA_FIM := 0.75

@export_group("Movimento")
## Velocidade normal (WASD ou analógico inteiro): caminhada com a espada no ombro
## (marcha_cavaleiro, acelerada para run_speed / VEL_ANIM_MARCHA). O nome ficou do tempo da corrida.
@export var run_speed: float = 1.4
## Caminhada lenta, espada à frente: Alt + WASD ou analógico pouco inclinado.
@export var walk_speed: float = 1.1
## Velocidade segurando o botão de correr (gasta stamina).
@export var sprint_speed: float = 5.8
## Abaixo desta inclinação do analógico (0 a 1) o personagem anda em vez de correr.
@export_range(0.0, 1.0) var walk_threshold: float = 0.5
@export var acceleration: float = 18.0
@export var deceleration: float = 24.0
## Fração do controle de movimento que sobra no ar.
@export_range(0.0, 1.0) var air_control: float = 0.3
## Rapidez com que o modelo gira para a direção do movimento.
@export var turn_speed: float = 12.0
@export var jump_velocity: float = 6.0

@export_group("Rolamento")
## Distância percorrida em um rolamento (m).
@export var roll_distance: float = 3.0
## Duração total do rolamento (s), incluindo levantar. A animação é esticada para caber.
@export var roll_duration: float = 1.1
@export var roll_stamina_cost: float = 20.0
## A partir desta fração da duração o rolamento pode ser cancelado por outro (fase de levantar).
@export_range(0.0, 1.0) var roll_cancel_from: float = 0.7
## Por quanto tempo (s) um Espaço apertado antes da hora fica guardado esperando a liberação.
@export var roll_buffer: float = 0.2
## Janela de invulnerabilidade (i-frames), em segundos desde o início do rolamento.
@export var roll_iframe_start: float = 0.05
@export var roll_iframe_end: float = 0.55

@export_group("Ataque")
## Stamina gasta por golpe do combo (golpes 1 a 4).
@export var attack_stamina_costs: Array[float] = [12.0, 12.0, 14.0, 22.0]
## A partir de quantos segundos de cada golpe o próximo pode começar (logo depois do impacto).
@export var attack_chain_from: Array[float] = [0.5, 0.48, 0.5, 1.0]
## A partir de quantos segundos de cada golpe o rolamento pode cancelar a recuperação.
@export var attack_roll_cancel_from: Array[float] = [0.55, 0.52, 0.55, 1.0]
## Por quanto tempo (s) um clique antes da hora fica guardado esperando a janela do próximo golpe.
@export var attack_buffer: float = 0.4
## Dano de cada golpe do combo (golpes 1 a 4). Os quadros em que a lâmina acerta ficam nos clipes
## (faixa de método que chama ativar_hitbox / desativar_hitbox).
@export var attack_damages: Array[int] = [15, 15, 18, 30]

@export_group("Stamina")
@export var max_stamina: float = 100.0
## Stamina recuperada por segundo.
@export var regen_rate: float = 20.0
## Segundos sem gastar stamina antes de começar a recuperar.
@export var regen_delay: float = 1.0
## Stamina gasta por segundo correndo.
@export var sprint_drain: float = 25.0

@export_group("Câmera")
@export var mouse_sensitivity: float = 0.0025
@export var pitch_min_deg: float = -60.0
@export var pitch_max_deg: float = 35.0

@export_group("Lock-on")
## Distância máxima (m) para travar num inimigo.
@export var lock_range: float = 15.0
## Velocidade (m/s) andando travado (strafe/ré/frente olhando o alvo). Alt travado ainda usa walk_speed.
## As animações têm ~1,0–1,24 m/s naturais; acima de ~1,5 o ritmo acelerado fica visível.
@export var lock_walk_speed: float = 1.4
## O travamento se solta se o alvo passar de lock_range × este fator (folga para não piscar no limite).
@export var lock_break_factor: float = 1.3
## Quão rápido a câmera gira para o alvo travado (maior = mais rígido).
@export var lock_camera_speed: float = 10.0
## Inclinação extra da câmera travada (graus; negativo = olha mais de cima).
@export var lock_pitch_offset_deg: float = -12.0
## Movimento horizontal do mouse (pixels) em lock_flick_window segundos que conta como "flick" para trocar de alvo.
@export var lock_flick_pixels: float = 60.0
@export var lock_flick_window: float = 0.15
## Tempo mínimo (s) entre duas trocas de alvo.
@export var lock_switch_cooldown: float = 0.35

@export_group("Guarda")
## Fração do dano que passa pela guarda (0 = bloqueio total).
@export_range(0.0, 1.0) var block_damage_factor: float = 0.2
## Stamina gasta por ponto de dano bloqueado. Sem stamina suficiente, a guarda quebra.
@export var block_stamina_per_damage: float = 1.5
## Duração (s) do lampejo branco da espada num deflect.
@export var deflect_flash: float = 0.12
## Volume (dB) do tilintar do deflect e do baque do bloqueio.
@export var volume_deflect_db: float = 0.0
@export var volume_bloqueio_db: float = -2.0

@export_group("Passos")
## Volume (dB) dos passos (os conjuntos já têm volumes relativos: lento < marcha < corrida).
@export var volume_passos_db: float = 0.0
## Volume (dB) da camada de armadura gravada (Audio/SFX/armadura), tocada junto com cada passo; soma-se a
## volume_passos_db. Lento e marcha usam o chacoalho leve; corrida usa o forte.
@export var volume_armadura_lento_db: float = -15.0
@export var volume_armadura_marcha_db: float = -7.0
@export var volume_armadura_corrida_db: float = -2.0
## Volume (dB) do chacoalho da armadura ao começar um rolamento.
@export var volume_rolamento_db: float = -2.0
## Velocidade (m/s) abaixo da qual o passo é do conjunto "lento" (Alt anda a 1.1) e acima da qual é "corrida".
@export var passo_limite_lento: float = 1.25
@export var passo_limite_corrida: float = 3.0
## Altura (m) acima do ponto mais baixo recente do pé para "armar" (pé no ar) e para "pisar" (tocar o som).
@export var passo_altura_armar: float = 0.07
@export var passo_altura_pisar: float = 0.03

@export_group("Comandos")
@export var input_left: StringName = &"move_left"
@export var input_right: StringName = &"move_right"
@export var input_forward: StringName = &"move_up"
@export var input_back: StringName = &"move_down"
@export var input_jump: StringName = &"jump"
@export var input_sprint: StringName = &"sprint"
## Segurar para andar devagar no teclado (no controle, basta inclinar pouco o analógico).
@export var input_walk: StringName = &"andar"
@export var input_attack: StringName = &"ataque_fraco"
@export var input_lock: StringName = &"lock_on"
## Apertar = deflect (janela curta no início, marcada no clipe); segurar = guarda; soltar = recuperação.
@export var input_guard: StringName = &"guarda"

@onready var health_bar: HealthBar = $HUD/HealthBarContainer/HealthBar
@onready var stamina_bar: ProgressBar = $HUD/StaminaBar
@onready var modelo: Node3D = $Cavaleiro
@onready var anim_player: AnimationPlayer = $Cavaleiro/AnimationPlayer
@onready var anim_tree: AnimationTree = $Cavaleiro/AnimationPlayer/AnimationTree
@onready var esqueleto: Skeleton3D = $Cavaleiro/Cavaleiro_Rig/GeneralSkeleton
@onready var hitbox_espada: Hitbox = $Cavaleiro/Cavaleiro_Rig/GeneralSkeleton/BoneAttachment3D/Espada/Hitbox
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var barra_alvo: BarraVidaAlvo = $HUD/BarraVidaAlvo
## Polo do cotovelo esquerdo que segue a dobra da animação (usado na guarda).
@onready var polo_cotovelo: PoloCotovelo = $Cavaleiro/Cavaleiro_Rig/GeneralSkeleton/PoloCotoveloDinamico
@onready var anim_playback: AnimationNodeStateMachinePlayback = anim_tree.get(PARAM_PLAYBACK)
## Modificadores que prendem a mão esquerda no cabo; soltos durante o rolamento.
@onready var maos_na_espada: Array[SkeletonModifier3D] = [
	$Cavaleiro/Cavaleiro_Rig/GeneralSkeleton/IK_MaoEsquerda,
	$Cavaleiro/Cavaleiro_Rig/GeneralSkeleton/RotacaoMaoEsquerda]

## true durante os i-frames do rolamento: take_damage é ignorado.
var invulneravel: bool = false
## Andadura escolhida pelo jogador: true = andar lento (Alt / analógico pouco inclinado).
## Guardada ao soltar o direcional, para a parada usar a mesma animação.
var _andar_lento: bool = false
## Movimento travado (lock-on sem correr): o corpo fica de frente para o alvo e anda de lado/de costas.
var _strafe: bool = false
## Peso da mistura travada na locomoção (0 = livre, 1 = travada), suavizado.
var _peso_travado: float = 0.0
## Peso do tronco do idle sobre a locomoção: 1 andando (todas as caminhadas), 0 na corrida.
var _peso_tronco: float = 1.0
var _rolando: bool = false
var _tempo_rolamento: float = 0.0
var _direcao_rolamento: Vector3 = Vector3.ZERO
## Tempo restante do comando de rolamento guardado (buffer); 0 = nenhum.
var _rolamento_pedido: float = 0.0

## Golpe atual do combo (0 a 3) e se está atacando.
var _atacando: bool = false
var _golpe: int = 0
var _tempo_ataque: float = 0.0
## Tempo restante do clique de ataque guardado (buffer); 0 = nenhum.
var _ataque_pedido: float = 0.0
## Cópias originais dos clipes de ataque (com o avanço do Root), para ler o root motion.
var _raiz_ataques: Array[Animation] = []

var _guarda: Guarda = Guarda.NENHUMA
var _tempo_guarda: float = 0.0
## Janela do deflect aberta (abrir_deflect/fechar_deflect, faixa de método do clipe bloqueio1).
var _janela_deflect: bool = false

## Inimigo travado pelo lock-on (null = câmera livre).
var alvo_travado: Personagem = null
## Soma do movimento horizontal recente do mouse (para detectar o flick) e tempo desde o último movimento.
var _flick_acumulado: Vector2 = Vector2.ZERO
var _flick_tempo: float = 0.0
var _troca_espera: float = 0.0

var stamina: float = 0.0:
	set(value):
		var anterior := stamina
		stamina = clampf(value, 0.0, max_stamina)
		stamina_changed.emit(stamina, max_stamina)
		if stamina <= 0.0 and anterior > 0.0:
			stamina_depleted.emit()
		elif stamina >= max_stamina and anterior < max_stamina:
			stamina_full.emit()

var _tempo_sem_gastar: float = 0.0
var _gastou_neste_quadro: bool = false


func _ready() -> void:
	_verificar_comandos()
	health_bar.bind_to(health_component)
	health_component.died.connect(die)
	stamina_changed.connect(_on_stamina_changed)
	stamina = max_stamina
	spring_arm.add_excluded_object(get_rid())
	# O AnimationTree pode ficar desligado no editor (para prévia no AnimationPlayer); no jogo sempre liga.
	anim_tree.active = true
	for nome in ANIMS_LOCOMOCAO:
		_tornar_in_place(nome)
		if anim_player.has_animation(nome):
			anim_player.get_animation(nome).loop_mode = Animation.LOOP_LINEAR  # os do Mixamo vêm sem loop
	# A duração do rolamento vem do export; o nó da animação é esticado para combinar.
	var no_rolamento := (anim_tree.tree_root as AnimationNodeStateMachine).get_node(ESTADO_ROLAMENTO)
	(no_rolamento as AnimationNodeAnimation).timeline_length = roll_duration
	for nome in ANIMS_ATAQUE:
		_raiz_ataques.append(_extrair_root_motion(nome))
	_capturar_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_capturar_mouse()
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif can_move and event.is_action_pressed(input_lock):
		if alvo_travado:
			_soltar_alvo()
		else:
			_travar_alvo(_inimigo_mais_proximo())
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and alvo_travado:
		# Travado: a câmera segue o alvo; um movimento rápido troca de alvo. Para o lado: vizinho
		# daquele lado. Para cima: o próximo mais distante; para baixo: o próximo mais perto.
		if _flick_tempo > lock_flick_window:
			_flick_acumulado = Vector2.ZERO
		_flick_acumulado += event.relative
		_flick_tempo = 0.0
		if _flick_acumulado.length() >= lock_flick_pixels and _troca_espera <= 0.0:
			if absf(_flick_acumulado.x) >= absf(_flick_acumulado.y):
				_trocar_alvo(signf(_flick_acumulado.x))
			else:
				# Mouse para cima = relative.y negativo = mais longe.
				_trocar_alvo_distancia(-signf(_flick_acumulado.y))
			_flick_acumulado = Vector2.ZERO
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		spring_arm.rotation.x = clampf(
			spring_arm.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func _process(delta: float) -> void:
	_atualizar_lock_on(delta)
	# Recupera stamina depois de um tempo sem gastar.
	if _gastou_neste_quadro:
		_tempo_sem_gastar = 0.0
	else:
		_tempo_sem_gastar += delta
		if _tempo_sem_gastar >= regen_delay and stamina < max_stamina:
			stamina += regen_rate * delta
	_gastou_neste_quadro = false


func _physics_process(delta: float) -> void:
	apply_gravity(delta, Input.is_action_pressed(input_jump))

	# Direção relativa à câmera, no plano do chão.
	var entrada := Vector2.ZERO
	if can_move:
		entrada = Input.get_vector(input_left, input_right, input_forward, input_back)
	var forca := minf(entrada.length(), 1.0)
	var direcao := Basis(Vector3.UP, camera_pivot.global_rotation.y) * Vector3(entrada.x, 0.0, entrada.y)
	direcao = direcao.normalized()

	_atualizar_maos_na_espada(delta)
	_detectar_passos(delta)

	# Espaço + direção = rolamento (guardado por roll_buffer s); espaço parado = pulo.
	_rolamento_pedido = maxf(_rolamento_pedido - delta, 0.0)
	if can_move and Input.is_action_just_pressed(input_jump):
		if forca > 0.01:
			_rolamento_pedido = roll_buffer
		elif can_jump and is_on_floor() and not _rolando:
			velocity.y = jump_velocity

	var pode_rolar := (not _rolando or _tempo_rolamento >= roll_duration * roll_cancel_from) \
		and (not _atacando or _tempo_ataque >= attack_roll_cancel_from[_golpe])
	if _rolamento_pedido > 0.0 and forca > 0.01 and pode_rolar and is_on_floor():
		if _iniciar_rolamento(direcao):
			_rolamento_pedido = 0.0
			_encerrar_guarda()
			_atacando = false
			_ataque_pedido = 0.0
			desativar_hitbox()  # rolou no meio do golpe: a lâmina para de acertar

	# Clique = ataque (guardado por attack_buffer s até abrir a janela do próximo golpe).
	_ataque_pedido = maxf(_ataque_pedido - delta, 0.0)
	if can_move and Input.is_action_just_pressed(input_attack):
		_ataque_pedido = attack_buffer
	if _ataque_pedido > 0.0 and is_on_floor() and _pode_atacar():
		if _iniciar_ataque(direcao, forca):
			_ataque_pedido = 0.0
			_encerrar_guarda()

	# Botão de guarda: deflect ao apertar (parado, andando ou na recuperação de uma guarda).
	if can_move and Input.is_action_just_pressed(input_guard) and is_on_floor() and not _rolando \
			and not _atacando and _guarda in [Guarda.NENHUMA, Guarda.RECUPERACAO]:
		_iniciar_deflect()
	elif can_move and Input.is_action_pressed(input_guard) and is_on_floor() and not _rolando \
			and not _atacando and _guarda == Guarda.NENHUMA:
		# Ainda segurando depois de um rolamento/golpe: volta direto à guarda, sem deflect.
		_guarda = Guarda.GUARDA
		_tempo_guarda = 0.0
		anim_playback.travel(ESTADO_GUARDA)

	if _atacando:
		_processar_ataque(delta)
		return

	if _rolando:
		_processar_rolamento(delta)
		return

	if _guarda != Guarda.NENHUMA:
		_processar_guarda(delta)
		return

	var velocidade_alvo := 0.0
	var travado := is_instance_valid(alvo_travado)
	var correndo := false
	if forca > 0.01:
		# Travado no lock-on, a andadura normal é o andar lento (espada à frente, pronto para lutar);
		# Shift ainda corre (e aí o corpo volta a virar para onde corre).
		if Input.is_action_pressed(input_walk):
			velocidade_alvo = walk_speed  # andar tem prioridade sobre o sprint (e não gasta stamina)
		elif Input.is_action_pressed(input_sprint) and drain(delta, sprint_drain):
			velocidade_alvo = sprint_speed
			correndo = true
		elif forca < walk_threshold:
			velocidade_alvo = walk_speed
		elif travado:
			velocidade_alvo = lock_walk_speed
		else:
			velocidade_alvo = run_speed
		_andar_lento = not correndo and (Input.is_action_pressed(input_walk) or forca < walk_threshold or travado)

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var taxa := acceleration if forca > 0.01 else deceleration
	if not is_on_floor():
		taxa *= air_control
	horizontal = horizontal.move_toward(direcao * velocidade_alvo, taxa * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	move_and_slide()
	_strafe = travado and not correndo
	if _strafe:
		_girar_modelo(alvo_travado.global_position - global_position, delta)
	else:
		_girar_modelo(direcao, delta)
	_peso_travado = move_toward(_peso_travado, 1.0 if _strafe else 0.0, 5.0 * delta)
	_atualizar_animacao()


## Vira o modelo suavemente para a direção do movimento.
func _girar_modelo(direcao: Vector3, delta: float) -> void:
	direcao.y = 0.0
	if direcao.length_squared() < 0.001:
		return
	var alvo := atan2(direcao.x, direcao.z)  # o modelo olha para +Z
	var peso := 1.0 - exp(-turn_speed * delta)
	modelo.global_rotation.y = lerp_angle(modelo.global_rotation.y, alvo, peso)


# --- Rolamento -------------------------------------------------------------

## Começa um rolamento na direção dada. Precisa de alguma stamina (como em Dark Souls,
## pode rolar com pouca e a barra vai a zero). Retorna false se não deu para rolar.
func _iniciar_rolamento(direcao: Vector3) -> bool:
	if stamina <= 0.0:
		return false
	stamina -= roll_stamina_cost
	_tempo_sem_gastar = 0.0
	_gastou_neste_quadro = true
	_rolando = true
	_tempo_rolamento = 0.0
	_direcao_rolamento = direcao
	modelo.global_rotation.y = atan2(direcao.x, direcao.z)  # vira na hora, sem suavizar
	# Dois estados com a mesma animação se alternam, para emendar rolamentos com mistura
	# (o StateMachine não aceita transição de um estado para ele mesmo).
	var proximo := ESTADO_ROLAMENTO_2 if anim_playback.get_current_node() == ESTADO_ROLAMENTO \
		else ESTADO_ROLAMENTO
	anim_playback.travel(proximo)
	SomEfeito.tocar(self, global_position + Vector3.UP * 0.6, SomEfeito.sorteio([SOM_ROLAMENTO], 1.04),
		volume_rolamento_db)
	return true


func _processar_rolamento(delta: float) -> void:
	_tempo_rolamento += delta
	var fracao := _tempo_rolamento / roll_duration
	invulneravel = _tempo_rolamento >= roll_iframe_start and _tempo_rolamento <= roll_iframe_end

	# Velocidade constante e depois freia; a área sob a curva dá exatamente roll_distance.
	var area := ROLAMENTO_FREIA_INICIO + (ROLAMENTO_FREIA_FIM - ROLAMENTO_FREIA_INICIO) * 0.5
	var vel_max := roll_distance / (roll_duration * area)
	var vel := vel_max * (1.0 - smoothstep(ROLAMENTO_FREIA_INICIO, ROLAMENTO_FREIA_FIM, fracao))
	velocity.x = _direcao_rolamento.x * vel
	velocity.z = _direcao_rolamento.z * vel
	move_and_slide()

	if fracao >= 1.0:
		_rolando = false
		invulneravel = false


# --- Ataque ----------------------------------------------------------------

## Pode começar um golpe: parado/andando, no fim do rolamento ou na janela de emenda do combo.
func _pode_atacar() -> bool:
	if _janela_deflect:
		return false  # o deflect compromete: dentro da janela não dá para trocar por um golpe
	if _rolando:
		return _tempo_rolamento >= roll_duration * roll_cancel_from
	if _atacando:
		return _tempo_ataque >= attack_chain_from[_golpe]
	return true


## Começa o próximo golpe do combo (ou o primeiro, se não estava atacando).
## Precisa de alguma stamina, como o rolamento. Retorna false se não deu para atacar.
func _iniciar_ataque(direcao: Vector3, forca: float) -> bool:
	if stamina <= 0.0:
		return false
	var proximo := (_golpe + 1) % ESTADOS_ATAQUE.size() if _atacando else 0
	stamina -= attack_stamina_costs[proximo]
	_tempo_sem_gastar = 0.0
	_gastou_neste_quadro = true
	_rolando = false
	invulneravel = false
	_atacando = true
	_golpe = proximo
	_tempo_ataque = 0.0
	desativar_hitbox()  # garante que a janela do golpe anterior não vaze para este
	# Como nos soulslike: travado, o golpe sai na direção do alvo; livre, para onde o analógico aponta.
	if alvo_travado:
		var para_alvo := alvo_travado.global_position - global_position
		if Vector2(para_alvo.x, para_alvo.z).length() > 0.01:
			modelo.global_rotation.y = atan2(para_alvo.x, para_alvo.z)
	elif forca > 0.01:
		modelo.global_rotation.y = atan2(direcao.x, direcao.z)
	anim_playback.travel(ESTADOS_ATAQUE[_golpe])
	return true


## Move o personagem pelo avanço gravado no osso Root do golpe e termina o golpe no fim do clipe.
func _processar_ataque(delta: float) -> void:
	var anim := _raiz_ataques[_golpe]
	var anterior := _tempo_ataque
	# O relógio do golpe só corre quando a animação dele já está tocando (ex.: se o clique veio
	# durante uma mistura, o StateMachine espera ela acabar); assim código e visual não se desencontram.
	# Depois que o golpe começou, o relógio corre sempre: se algo tirar o StateMachine do estado
	# de ataque antes da hora (ex.: transição automática), o golpe ainda termina e o controle volta.
	if _tempo_ataque > 0.0 or anim_playback.get_current_node() == ESTADOS_ATAQUE[_golpe]:
		_tempo_ataque = minf(_tempo_ataque + delta, anim.length)
	var trilha := anim.find_track(TRILHA_RAIZ, Animation.TYPE_POSITION_3D)
	var passo := Vector3.ZERO
	if trilha != -1:
		passo = anim.position_track_interpolate(trilha, _tempo_ataque) \
			- anim.position_track_interpolate(trilha, anterior)
	# O avanço está no espaço do esqueleto, que gira junto com o modelo.
	passo = esqueleto.global_basis * passo
	velocity.x = passo.x / delta
	velocity.z = passo.z / delta
	move_and_slide()
	# A volta para a locomoção é comandada daqui, só no fim do clipe: se fosse automática ela começaria
	# antes do fim (durante a mistura) e um clique nesse trecho fazia o próximo golpe dar um tranco.
	if _tempo_ataque >= anim.length:
		_atacando = false
		desativar_hitbox()
		anim_playback.travel(&"Locomocao")


## Chamado pela faixa de método dos clipes de ataque no primeiro quadro em que a lâmina corta.
func ativar_hitbox() -> void:
	if _atacando:
		hitbox_espada.ativar(attack_damages[_golpe])


## Chamado pela faixa de método no fim do corte (e pelo código ao cancelar/terminar o golpe).
func desativar_hitbox() -> void:
	hitbox_espada.desativar()


## Guarda uma cópia do clipe de ataque com o avanço do Root e deixa o clipe tocado "in place"
## (só o código move o personagem, como na locomoção).
func _extrair_root_motion(nome: StringName) -> Animation:
	if not anim_player.has_animation(nome):
		push_warning("Animação não encontrada: %s" % nome)
		return Animation.new()
	var anim := anim_player.get_animation(nome)
	var original := anim.duplicate(true) as Animation
	var trilha := anim.find_track(TRILHA_RAIZ, Animation.TYPE_POSITION_3D)
	if trilha != -1 and anim.track_get_key_count(trilha) > 0:
		var inicio: Vector3 = anim.track_get_key_value(trilha, 0)
		for i in anim.track_get_key_count(trilha):
			var p: Vector3 = anim.track_get_key_value(trilha, i)
			anim.track_set_key_value(trilha, i, Vector3(inicio.x, p.y, inicio.z))
	return original


## Solta a mão esquerda da espada durante o rolamento e na caminhada com a espada no ombro
## (só a direita segura), e a devolve depois, sem estalo.
func _atualizar_maos_na_espada(delta: float) -> void:
	var alvo := 1.0
	if _rolando:
		alvo = 0.0
	elif not _atacando and anim_playback.get_current_node() == &"Locomocao":
		# Peso da caminhada no ombro na mistura (1 em BLEND_MARCHA, 0 em parado/corrida).
		# Na mistura travada as duas mãos seguram a espada.
		# O tronco do idle também segura com as duas mãos.
		var b: float = anim_tree.get(PARAM_BLEND)
		alvo = lerpf(clampf(absf(b - BLEND_MARCHA), 0.0, 1.0), 1.0, maxf(_peso_travado, _peso_tronco))
	for m in maos_na_espada:
		m.influence = move_toward(m.influence, alvo, 8.0 * delta)
	# Na guarda o polo fixo do cotovelo fica do lado errado (cotovelo dobrava para dentro):
	# lá o polo segue a dobra do próprio clipe.
	var polo_alvo := 1.0 if _guarda != Guarda.NENHUMA else 0.0
	polo_cotovelo.peso = move_toward(polo_cotovelo.peso, polo_alvo, 6.0 * delta)


## Quem desferiu o golpe que está sendo processado agora (recebe o dano de postura do deflect).
var _atacante_atual: Node = null


func receber_ataque(amount: int, atacante: Node) -> void:
	_atacante_atual = atacante
	take_damage(amount)
	_atacante_atual = null


func take_damage(amount: int) -> void:
	if invulneravel:
		return
	# #insira aqui: checar se o golpe veio pela frente (hoje o inimigo não informa a origem)
	if _janela_deflect:
		_deflect(amount)
		return
	if _guarda in [Guarda.DEFLECT, Guarda.GUARDA]:
		_bloquear(amount)
		return
	super.take_damage(amount)


# --- Guarda (deflect / bloqueio) ---------------------------------------------

func _iniciar_deflect() -> void:
	_guarda = Guarda.DEFLECT
	_tempo_guarda = 0.0
	# A faixa de método do clipe abre a janela no quadro 0; abre aqui também para não depender
	# do primeiro quadro ser tocado (mistura de entrada).
	abrir_deflect()
	if is_instance_valid(alvo_travado):
		var para_alvo := alvo_travado.global_position - global_position
		if Vector2(para_alvo.x, para_alvo.z).length() > 0.01:
			modelo.global_rotation.y = atan2(para_alvo.x, para_alvo.z)
	anim_playback.travel(ESTADO_DEFLECT)


func _processar_guarda(delta: float) -> void:
	_tempo_guarda += delta
	# Parado na guarda (freia o que sobrou da caminhada) e virado para o alvo travado.
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, deceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	if is_instance_valid(alvo_travado):
		_girar_modelo(alvo_travado.global_position - global_position, delta)
	var segurando := Input.is_action_pressed(input_guard)
	match _guarda:
		Guarda.DEFLECT:
			if _tempo_guarda >= _duracao(ANIM_DEFLECT):
				fechar_deflect()
				if segurando:
					_guarda = Guarda.GUARDA
					anim_playback.travel(ESTADO_GUARDA)
				else:
					_entrar_recuperacao()
		Guarda.GUARDA:
			if not segurando:
				_entrar_recuperacao()
		Guarda.RECUPERACAO:
			if _tempo_guarda >= _duracao(ANIM_RECUPERACAO_GUARDA):
				_guarda = Guarda.NENHUMA
				anim_playback.travel(&"Locomocao")


func _entrar_recuperacao() -> void:
	_guarda = Guarda.RECUPERACAO
	_tempo_guarda = 0.0
	anim_playback.travel(ESTADO_RECUPERACAO_GUARDA)


## Sai da guarda sem animação própria (rolamento ou ataque assumem o StateMachine).
func _encerrar_guarda() -> void:
	_guarda = Guarda.NENHUMA
	fechar_deflect()


func _duracao(anim: StringName) -> float:
	return anim_player.get_animation(anim).length if anim_player.has_animation(anim) else 0.5


## Chamado pela faixa de método do clipe de deflect.
func abrir_deflect() -> void:
	if _guarda == Guarda.DEFLECT:
		_janela_deflect = true


## Chamado pela faixa de método do clipe de deflect (e pelo código ao sair dele).
func fechar_deflect() -> void:
	_janela_deflect = false


func _deflect(dano: float) -> void:
	print("Deflect! (%d de dano desviado)" % dano)
	_piscar_espada()
	deflect_realizado.emit(dano)
	if is_instance_valid(_atacante_atual) and _atacante_atual.has_method(&"sofrer_deflect"):
		_atacante_atual.sofrer_deflect(dano)
	var contato := _soltar_faiscas(Faiscas.DEFLECT)
	SomEfeito.tocar(self, contato, SomEfeito.sorteio(SONS_DEFLECT), volume_deflect_db)
	# #insira aqui: Fervor


func _bloquear(dano: float) -> void:
	var custo := dano * block_stamina_per_damage
	_tempo_sem_gastar = 0.0
	_gastou_neste_quadro = true
	if stamina >= custo:
		stamina -= custo
		var passou := roundf(dano * block_damage_factor)
		print("Bloqueio: %d de dano, passou %d, stamina -%d" % [dano, passou, custo])
		if passou > 0.0:
			super.take_damage(int(passou))
		golpe_bloqueado.emit(dano, passou)
		var contato := _soltar_faiscas(Faiscas.BLOQUEIO)
		SomEfeito.tocar(self, contato, SomEfeito.sorteio(SONS_BLOQUEIO), volume_bloqueio_db)
		# #insira aqui: recuo da guarda
	else:
		# Sem stamina: a guarda quebra e o golpe passa inteiro.
		stamina = 0.0
		print("Guarda quebrada! %d de dano" % dano)
		super.take_damage(int(dano))
		guarda_quebrada.emit()
		_entrar_recuperacao()
		# #insira aqui: animação de guarda quebrada (atordoado)


## Passos: o som toca quando um pé POUSA, lido da pose do esqueleto (vale para qualquer ciclo, mistura ou
## velocidade de animação: a cadência sai da própria animação). Cada pé guarda o ponto mais baixo recente
## (desce na hora, sobe devagar); pé acima dele + passo_altura_armar = no ar; voltando abaixo de
## + passo_altura_pisar = pisou. Conjunto de som pela velocidade: lento / marcha / corrida.
const CONJUNTOS_PASSOS: Array[StringName] = [&"lento", &"marcha", &"corrida"]
var _sons_passos: Dictionary = {}
## Camada de armadura (gravação do Carlos, recortada um chacoalho por passo): leve (lento/marcha), forte (corrida).
var _sons_armadura: Dictionary = {}
const SOM_ROLAMENTO: AudioStream = preload("res://Audio/SFX/armadura/rolamento_armadura.wav")
var _ossos_pes: PackedInt32Array = []
var _chao_pe: Array[float] = [INF, INF]
var _pe_no_ar: Array[bool] = [false, false]


func _detectar_passos(delta: float) -> void:
	if _ossos_pes.is_empty():
		_ossos_pes = [esqueleto.find_bone("LeftFoot"), esqueleto.find_bone("RightFoot")]
		for conjunto in CONJUNTOS_PASSOS:
			var lista: Array[AudioStream] = []
			for i in range(1, 7):
				lista.append(load("res://Audio/SFX/passos/passo_%s_%d.wav" % [conjunto, i]))
			_sons_passos[conjunto] = SomEfeito.sorteio(lista, 1.05)
		for forca in [&"leve", &"forte"]:
			var lista: Array[AudioStream] = []
			for i in range(1, 9):
				lista.append(load("res://Audio/SFX/armadura/armadura_%s_%d.wav" % [forca, i]))
			_sons_armadura[forca] = SomEfeito.sorteio(lista, 1.05)
	var vel := Vector2(velocity.x, velocity.z).length()
	for i in 2:
		var pe := esqueleto.global_transform * esqueleto.get_bone_global_pose(_ossos_pes[i]).origin
		var altura := pe.y - global_position.y
		_chao_pe[i] = minf(_chao_pe[i] + 0.05 * delta, altura)
		if altura > _chao_pe[i] + passo_altura_armar:
			_pe_no_ar[i] = true
		elif _pe_no_ar[i] and altura < _chao_pe[i] + passo_altura_pisar:
			_pe_no_ar[i] = false
			if is_on_floor() and vel > 0.3 and not _rolando:
				var conjunto := &"marcha"
				if vel < passo_limite_lento:
					conjunto = &"lento"
				elif vel > passo_limite_corrida:
					conjunto = &"corrida"
				SomEfeito.tocar(self, pe, _sons_passos[conjunto], volume_passos_db)
				var vol_armadura: float = {&"lento": volume_armadura_lento_db, &"marcha": volume_armadura_marcha_db,
					&"corrida": volume_armadura_corrida_db}[conjunto]
				SomEfeito.tocar(self, pe, _sons_armadura[&"forte" if conjunto == &"corrida" else &"leve"],
					volume_passos_db + vol_armadura)
				passo_dado.emit(i, conjunto)


## Faíscas no ponto da lâmina mais perto do peito de quem atacou, voando na direção dele (e para cima).
## Sem atacante conhecido (ex.: DamageCube), saem do meio da lâmina, para a frente do cavaleiro.
func _soltar_faiscas(preset: Dictionary) -> Vector3:
	var espada := hitbox_espada.get_parent() as Node3D
	var base := espada.global_position
	var eixo := espada.global_basis.y.normalized()   # a lâmina corre pelo Y local da Espada
	var frente := modelo.global_basis.z.normalized()
	var alvo := base + eixo * 0.6 + frente
	if is_instance_valid(_atacante_atual) and _atacante_atual is Node3D:
		alvo = (_atacante_atual as Node3D).global_position + Vector3.UP * 1.2
	var t := clampf((alvo - base).dot(eixo), FAISCA_LAMINA_MIN, FAISCA_LAMINA_MAX)
	var ponto := base + eixo * t
	var direcao := (alvo - ponto)
	direcao.y = 0.0
	direcao = direcao.normalized() if direcao.length() > 0.001 else frente
	# Principalmente para cima e para os lados: na direção do atacante elas somem dentro do corpo dele.
	Faiscas.emitir(self, ponto, direcao * 0.35 + Vector3.UP, preset)
	return ponto


func _piscar_espada() -> void:
	var espada := hitbox_espada.get_parent()
	for malha in espada.find_children("*", "MeshInstance3D", true, false):
		var m := malha as MeshInstance3D
		var branco := StandardMaterial3D.new()
		branco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		branco.albedo_color = Color(1, 1, 1, 0.85)
		branco.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_overlay = branco
		m.create_tween().tween_callback(m.set.bind(&"material_overlay", null)).set_delay(deflect_flash)


## Escolhe a mistura de locomoção pela andadura e pela velocidade real, e ajusta o ritmo da
## animação para os pés acompanharem o chão. O eixo do BlendSpace é de andadura (ver BLEND_*):
## parado ↔ andar lento (Alt) de um lado; parado ↔ caminhada no ombro ↔ corrida do outro.
func _atualizar_animacao() -> void:
	var velocidade := Vector2(velocity.x, velocity.z).length()
	var blend := 0.0
	var escala := 1.0
	if _andar_lento and velocidade <= walk_speed + 0.01:
		var f := clampf(velocidade / walk_speed, 0.0, 1.0)
		blend = BLEND_ANDAR * f
		escala = lerpf(1.0, velocidade / VEL_ANIM_ANDAR, f)
	elif velocidade <= run_speed:
		var f := clampf(velocidade / run_speed, 0.0, 1.0)
		blend = BLEND_MARCHA * f
		escala = lerpf(1.0, velocidade / VEL_ANIM_MARCHA, f)
	else:
		# Caminhada → sprint: mistura as duas e o ritmo vai de um a outro.
		var t := clampf((velocidade - run_speed) / maxf(sprint_speed - run_speed, 0.01), 0.0, 1.0)
		blend = lerpf(BLEND_MARCHA, BLEND_CORRER, t)
		escala = lerpf(velocidade / VEL_ANIM_MARCHA, velocidade / VEL_ANIM_CORRER, t)

	# Mistura travada (lock-on): direção do movimento vista pelo corpo, que olha para o alvo.
	# O modelo olha para +Z; a direita dele é −X.
	var frente := modelo.global_basis.z
	var direita := -modelo.global_basis.x
	var local := Vector2(Vector3(velocity.x, 0.0, velocity.z).dot(direita),
		Vector3(velocity.x, 0.0, velocity.z).dot(frente))
	var posicao := local / maxf(walk_speed, 0.01)
	if posicao.length() > 1.0:
		posicao = posicao.normalized()
	var escala_travada := 1.0
	var soma := absf(local.x) + absf(local.y)
	if soma > 0.01:
		# Velocidade natural do clipe misturado, ponderada pela direção.
		var vel_x := VEL_ANIM_DIREITA if local.x > 0.0 else VEL_ANIM_ESQUERDA
		var vel_y := VEL_ANIM_ANDAR if local.y > 0.0 else VEL_ANIM_TRAS
		var natural := (absf(local.x) * vel_x + absf(local.y) * vel_y) / soma
		escala_travada = lerpf(1.0, velocidade / natural, clampf(velocidade / walk_speed, 0.0, 1.0))
		# (a mistura chega à borda do BlendSpace em walk_speed; daí para cima só o ritmo acelera)
	# Tronco do idle em todas as caminhadas; some só na passagem caminhada → corrida (blend 1 → 2).
	_peso_tronco = lerpf(clampf(BLEND_CORRER - blend, 0.0, 1.0), 1.0, _peso_travado)
	anim_tree.set(PARAM_PESO_TRONCO, _peso_tronco)
	anim_tree.set(PARAM_TRAVADO, posicao)
	anim_tree.set(PARAM_PESO_TRAVADO, _peso_travado)
	anim_tree.set(PARAM_BLEND, blend)
	anim_tree.set(PARAM_ESCALA, lerpf(escala, escala_travada, _peso_travado))


## Remove o avanço horizontal do quadril, mantendo o balanço do corpo.
## Pode rodar mais de uma vez: na segunda o avanço já é zero.
func _tornar_in_place(nome: StringName) -> void:
	if not anim_player.has_animation(nome):
		push_warning("Animação não encontrada: %s" % nome)
		return
	var anim := anim_player.get_animation(nome)
	var trilha := anim.find_track(TRILHA_QUADRIL, Animation.TYPE_POSITION_3D)
	if trilha == -1:
		return
	var total := anim.track_get_key_count(trilha)
	if total < 2 or anim.length <= 0.0:
		return
	var inicio: Vector3 = anim.track_get_key_value(trilha, 0)
	var avanco: Vector3 = anim.track_get_key_value(trilha, total - 1) - inicio
	avanco.y = 0.0
	for i in total:
		var fracao := anim.track_get_key_time(trilha, i) / anim.length
		var posicao: Vector3 = anim.track_get_key_value(trilha, i)
		anim.track_set_key_value(trilha, i, posicao - avanco * fracao)


# --- Stamina ---------------------------------------------------------------

## Gasta stamina continuamente (por segundo). Retorna false se acabou.
func drain(delta: float, rate: float) -> bool:
	_gastou_neste_quadro = true
	if stamina <= 0.0:
		return false
	stamina -= rate * delta
	return true


## Gasta uma quantidade fixa de uma vez (ataque, rolamento). Retorna false se não houver o bastante.
func try_consume(amount: float) -> bool:
	if stamina < amount:
		return false
	stamina -= amount
	_tempo_sem_gastar = 0.0
	return true


func has_stamina(amount: float = 0.0) -> bool:
	return stamina > amount


func _on_stamina_changed(atual: float, maxima: float) -> void:
	stamina_bar.max_value = maxima
	stamina_bar.value = atual


# --- Outros ----------------------------------------------------------------

func die() -> void:
	# Sobrescreve Personagem.die(): o Player não deve sumir da cena.
	can_move = false
	can_jump = false
	print("Player morreu")  # aqui entra a animação de morte / tela de game over


# --- Lock-on ---------------------------------------------------------------

## Inimigos que podem ser travados: personagens vivos (não o Player) dentro de lock_range.
func _candidatos_lock() -> Array[Personagem]:
	var lista: Array[Personagem] = []
	for no in get_tree().get_nodes_in_group(&"enemy"):
		var p := no as Personagem
		if p == null or p == self or not is_instance_valid(p) or not _esta_vivo(p):
			continue
		if global_position.distance_to(p.global_position) <= lock_range:
			lista.append(p)
	return lista


func _esta_vivo(p: Personagem) -> bool:
	return p.health_component != null and p.health_component.health > 0


func _inimigo_mais_proximo() -> Personagem:
	var melhor: Personagem = null
	var menor := INF
	for p in _candidatos_lock():
		var d := global_position.distance_to(p.global_position)
		if d < menor:
			menor = d
			melhor = p
	return melhor


func _travar_alvo(alvo: Personagem) -> void:
	if alvo == null:
		return
	alvo_travado = alvo
	_troca_espera = lock_switch_cooldown
	_flick_acumulado = Vector2.ZERO
	barra_alvo.seguir(alvo)


func _soltar_alvo() -> void:
	alvo_travado = null
	barra_alvo.seguir(null)


## Troca para o inimigo mais próximo (em ângulo, visto da câmera) do lado indicado: +1 direita, −1 esquerda.
func _trocar_alvo(lado: float) -> void:
	if alvo_travado == null:
		return
	var angulo_atual := _angulo_na_camera(alvo_travado.global_position)
	var melhor: Personagem = null
	var menor := INF
	for p in _candidatos_lock():
		if p == alvo_travado:
			continue
		var delta_ang := angle_difference(angulo_atual, _angulo_na_camera(p.global_position))
		if delta_ang * lado <= 0.0:
			continue
		if absf(delta_ang) < menor:
			menor = absf(delta_ang)
			melhor = p
	if melhor:
		_travar_alvo(melhor)


## Troca para o próximo alvo em distância: +1 = o mais perto entre os mais distantes que o atual,
## −1 = o mais distante entre os mais próximos que o atual.
func _trocar_alvo_distancia(sentido: float) -> void:
	if not is_instance_valid(alvo_travado):
		return
	var atual := global_position.distance_to(alvo_travado.global_position)
	var melhor: Personagem = null
	var menor := INF
	for p in _candidatos_lock():
		if p == alvo_travado:
			continue
		var diferenca := (global_position.distance_to(p.global_position) - atual) * sentido
		if diferenca > 0.0 and diferenca < menor:
			menor = diferenca
			melhor = p
	if melhor:
		_travar_alvo(melhor)


## Ângulo horizontal do ponto em relação à frente da câmera (positivo = à direita).
func _angulo_na_camera(ponto: Vector3) -> float:
	var v := ponto - global_position
	var frente := -camera_pivot.global_basis.z
	var direita := camera_pivot.global_basis.x
	return atan2(v.dot(direita), v.dot(frente))


## Mantém o alvo válido (vivo e no alcance) e gira a câmera para ele.
func _atualizar_lock_on(delta: float) -> void:
	_flick_tempo += delta
	_troca_espera = maxf(_troca_espera - delta, 0.0)
	# Alvo destruído (queue_free) vira "objeto liberado", que o Godot compara como null:
	# por isso is_instance_valid antes de qualquer teste com null, senão a trava nunca solta.
	if not is_instance_valid(alvo_travado):
		if alvo_travado != null or barra_alvo.visible:
			_soltar_alvo()
		return
	if not _esta_vivo(alvo_travado) \
			or global_position.distance_to(alvo_travado.global_position) > lock_range * lock_break_factor:
		_soltar_alvo()
		return
	var altura: float = alvo_travado.get(&"altura_barra_vida") if alvo_travado.get(&"altura_barra_vida") != null else 2.0
	var ponto := alvo_travado.global_position + Vector3.UP * altura * 0.5
	var d := ponto - camera_pivot.global_position
	var horizontal := Vector2(d.x, d.z).length()
	if horizontal < 0.05:
		return
	var peso := 1.0 - exp(-lock_camera_speed * delta)
	camera_pivot.rotation.y = lerp_angle(camera_pivot.rotation.y, atan2(-d.x, -d.z), peso)
	var pitch := clampf(atan2(d.y, horizontal) + deg_to_rad(lock_pitch_offset_deg),
		deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	spring_arm.rotation.x = lerpf(spring_arm.rotation.x, pitch, peso)


func _capturar_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _verificar_comandos() -> void:
	for acao in [input_left, input_right, input_forward, input_back, input_jump, input_sprint, input_attack, input_walk, input_lock, input_guard]:
		if not InputMap.has_action(acao):
			push_error("Ação de comando não encontrada no Input Map: %s" % acao)
