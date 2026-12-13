# Inimigo.gd
class_name Inimigo
extends Personagem

enum State { IDLE, CHASING, ATTACKING, RETURNING, ATORDOADO, FLINCH, MORTO }

@export_group("IA")
@export var detection_radius: float = 8.0
@export var attack_radius: float = 1.5
@export var chase_speed: float = 3.5         # m/s (o Player corre a 4.2)
@export var attack_damage: float = 15.0   # só no ataque antigo (sem `ataques`); os animados usam o dano de cada um
## Intervalo mínimo (s) entre dois ataques quaisquer, contado do início do anterior. Cada ataque animado
## ainda tem o seu cooldown interno (AtaqueInimigo.cooldown).
@export var attack_cooldown: float = 1.2
@export var leash_range: float = 15.0
@export var deceleration: float = 20.0    # m/s² de frenagem ao entrar em IDLE

@export_group("Animação")
## AnimationPlayer do modelo. Vazio = inimigo sem animação (ex.: cápsula de teste).
## Cada tipo de inimigo (cena própria) escolhe aqui os seus clipes.
@export var anim_player: AnimationPlayer
@export var anim_idle: StringName
@export var anim_andar: StringName
## Velocidade (m/s) em que o clipe de andar casa os pés com o chão; o ritmo acompanha a velocidade real.
@export var anim_andar_velocidade: float = 1.0
## Tempo (s) de mistura entre clipes.
@export var anim_mistura: float = 0.25
## Clipe do flinch (equilíbrio zerado). Só vale se o inimigo tiver um "equilibrio_component".
@export var anim_flinch: StringName
## Ataques animados deste inimigo (cada um com clipes, peso, cooldown interno, chance de combo e dano).
## Vazio = ataque antigo (aviso por tempo, sem animação, dano attack_damage), como na cápsula de teste.
@export var ataques: Array[AtaqueInimigo] = []

@export_group("Lock-on")
## Altura (m acima da origem) da barra de vida flutuante quando este inimigo é travado.
@export var altura_barra_vida: float = 2.25

@export_group("Aviso do golpe")
## Segundos entre o aviso (o inimigo brilha) e o golpe: é a deixa para o deflect.
## #insira aqui: trocar pelo telegraph da animação de ataque quando o inimigo tiver uma
@export var tempo_aviso: float = 0.55
## Brilho dos ataques ardilosos (vermelho; junto com a caveira sobre a cabeça, `_mostrar_caveira`).
@export var cor_aviso: Color = Color(1.0, 0.06, 0.04, 0.6)
## Som tocado junto com a caveira do ataque ardiloso.
@export var som_ardiloso: AudioStream = preload("res://Audio/SFX/golpe_ardiloso.mp3")
@export var volume_ardiloso_db: float = 0.0

@export_group("Postura")
## Postura que o inimigo ganha por ponto de dano levado.
@export var postura_por_dano: float = 0.5
## Postura que ganha quando o golpe dele é desviado (deflect), por ponto de dano do golpe.
@export var postura_por_deflect: float = 2.0
## Segundos atordoado depois de ter a postura quebrada.
@export var duracao_atordoado: float = 3.0
## Som ao quebrar a postura ("stance break" do Carlos, 1,0 s), tocado no corpo do inimigo.
@export var som_postura_quebrada: AudioStream = preload("res://Audio/SFX/quebra_postura.mp3")
@export var volume_postura_quebrada_db: float = 0.0

@export_group("Morte")
## Clipe da morte (sem loop). Vazio = some na hora, como antes (o Clérigo, chefe, tem a vitória da LutaChefe).
@export var anim_morte: StringName
## Segundos queimando depois do clipe (QueimaMorte); 0 = some no fim do clipe, sem fogo.
@export var tempo_queima: float = 3.0
## Som do corpo pegando fogo ("fire death" do Carlos, 2,0 s), no começo da queima.
@export var som_queima: AudioStream = preload("res://Audio/SFX/fogo_morte.mp3")
@export var volume_queima_db: float = 0.0
## Malha trocada na morte (ex.: a do Sacrificado cortado ao meio): a `malha_viva` some e esta aparece, com os
## mesmos materiais; a superfície 1 dela (as tampas do corte) usa `material_corte`.
@export var malha_viva: NodePath
@export var malha_morte: NodePath
@export var material_corte: Material
## Corpo mole (Ragdoll, ragdoll.gd) em vez do clipe de morte; queima depois de `ragdoll_espera` s.
@export var ragdoll: bool = false
## Ossos sem junta no ragdoll (ex.: "Spine" = cortado ao meio, as metades caem separadas).
@export var ragdoll_soltos: PackedStringArray = []
@export var ragdoll_espera: float = 2.5
## Empurrão (impulso, kg·m/s por peça) para longe de quem matou, nas peças da metade de cima e de baixo.
@export var ragdoll_empurrao_cima: float = 1.6
@export var ragdoll_empurrao_baixo: float = 0.4

var current_state: State = State.IDLE
## true enquanto o Player executa o crítico neste inimigo: o atordoamento não acaba sozinho e ele fica parado.
var _em_critico: bool = false
var postura: PosturaComponent
## Equilíbrio (poise). Sem o nó, este inimigo não sofre flinch.
var equilibrio: EquilibrioComponent
var _estado_antes_flinch: State = State.IDLE
var _aviso_restante: float = -1.0   # < 0 = sem golpe sendo preparado
var _atordoado_restante: float = 0.0
var _estado_antes_atordoado: State = State.IDLE
var _icone_atordoado: MeshInstance3D
var target: Node3D = null
var _attack_timer: float = 0.0
var _spawn_position: Vector3
var _spawn_captured: bool = false
var _ataque_atual: AtaqueInimigo = null
var _golpe_atual: int = -1   # índice em _ataque_atual.clipes do golpe tocando; -1 = não está atacando
var _cooldown_ataques: Array[float] = []   # restante (s) do cooldown interno de cada item de `ataques`
## Hitboxes do inimigo (filhas em qualquer nível, ex.: nas mãos), pelo nome do nó. As faixas de método dos
## clipes ligam uma delas com golpe_ativar("Nome") e desligam com golpe_desativar().
var _hitboxes: Dictionary = {}
## Avanço do corpo durante o golpe (m/s para a frente). Animado por uma faixa de valor do próprio clipe
## (caminho "..:velocidade_golpe"), como o resto do frame data; 0 fora dos golpes.
var velocidade_golpe: float = 0.0
## Rastreio durante o golpe (graus/s que o corpo vira para o alvo). Animado pelo clipe ("..:rastreio"), como a
## velocidade_golpe: forte na preparação, 0 perto do impacto (dá para rolar para o lado). 0 fora dos golpes.
var rastreio: float = 0.0
## Buffs (ex.: a bênção do Cultista de Baphomet, BencaoBaphomet): multiplicam o dano que este inimigo causa (golpes
## e bolas de fogo) e o que recebe (golpes e crítico). 1 = sem buff.
var multiplicador_dano_causado: float = 1.0
var multiplicador_dano_recebido: float = 1.0
## Quem deu o último golpe (direção do empurrão do ragdoll).
var _ultimo_atacante: Node3D = null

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
	equilibrio = get_node_or_null(^"equilibrio_component") as EquilibrioComponent
	if anim_player and anim_player.has_animation(anim_flinch):
		anim_player.get_animation(anim_flinch).loop_mode = Animation.LOOP_NONE
	_criar_icone_atordoado()
	# O raio da área de detecção segue o export (cópia do formato: cada instância pode ter o seu).
	var forma := detection_area.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if forma and forma.shape is SphereShape3D:
		forma.shape = forma.shape.duplicate()
		(forma.shape as SphereShape3D).radius = detection_radius
	for h in find_children("*", "Hitbox", true, false):
		h.dono = self   # nunca acerta a própria hurtbox
		_hitboxes[StringName(h.name)] = h
	if anim_player:
		anim_player.animation_finished.connect(_on_animacao_terminou)
		for clipe in [anim_idle, anim_andar]:
			if anim_player.has_animation(clipe):
				anim_player.get_animation(clipe).loop_mode = Animation.LOOP_LINEAR
		if anim_player.has_animation(anim_morte):
			anim_player.get_animation(anim_morte).loop_mode = Animation.LOOP_NONE
	var morta := get_node_or_null(malha_morte) as MeshInstance3D
	if morta:
		morta.visible = false

func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	if current_state == State.MORTO:
		velocity.x = move_toward(velocity.x, 0, deceleration * delta)
		velocity.z = move_toward(velocity.z, 0, deceleration * delta)
		move_and_slide()
		return

	if not _spawn_captured:
		_spawn_position = global_position
		_spawn_captured = true

	if current_state == State.CHASING or current_state == State.ATTACKING:
		_punir_cura()
	if current_state == State.IDLE or current_state == State.RETURNING:
		_procurar_alvo()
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
			if not _em_critico:
				_atordoado_restante -= delta
			if _atordoado_restante <= 0.0 and not _em_critico:
				_fim_atordoado()
		State.FLINCH:
			velocity.x = move_toward(velocity.x, 0, deceleration * delta)
			velocity.z = move_toward(velocity.z, 0, deceleration * delta)
	# Saiu do ataque no meio do aviso (alvo fugiu, morreu, etc.): o golpe é cancelado.
	if current_state != State.ATTACKING and _aviso_restante >= 0.0:
		_limpar_aviso()
	if current_state != State.ATTACKING and _golpe_atual >= 0:
		golpe_desativar()
		velocidade_golpe = 0.0
		rastreio = 0.0
		_golpe_atual = -1
		_ataque_atual = null
	for i in _cooldown_ataques.size():
		_cooldown_ataques[i] = maxf(_cooldown_ataques[i] - delta, 0.0)
	# Caveira do ataque ardiloso: some quando o ataque termina ou é interrompido.
	if _icone_ardiloso and _icone_ardiloso.visible and _golpe_atual < 0:
		_icone_ardiloso.visible = false
	if _icone_ardiloso and _icone_ardiloso.visible:
		_icone_ardiloso.position = Vector3.UP * _altura_caveira()

	move_and_slide()
	_atualizar_animacao()


## Idle parado, andar em movimento (ritmo pela velocidade real). Ataque, atordoado etc. entram aqui depois.
func _atualizar_animacao() -> void:
	if anim_player == null or _golpe_atual >= 0 or current_state == State.FLINCH:
		return
	var vel :=Vector2(velocity.x, velocity.z).length()
	if vel > 0.1 and anim_andar != &"":
		if anim_player.current_animation != anim_andar:
			anim_player.play(anim_andar, anim_mistura)
		anim_player.speed_scale = vel / maxf(anim_andar_velocidade, 0.01)
	elif anim_idle != &"":
		if anim_player.current_animation != anim_idle:
			anim_player.play(anim_idle, anim_mistura)
		anim_player.speed_scale = 1.0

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
	if _ataque_de_longe(delta, distance_to_target):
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
	if not ataques.is_empty():
		_ataque_animado(delta, distance)
		return
	# Golpe já anunciado: termina mesmo que o alvo recue um pouco (dá para fugir rolando/saindo de alcance).
	if _aviso_restante >= 0.0:
		_aviso_restante -= delta
		if _aviso_restante < 0.0:
			_limpar_aviso()
			tocar_swoosh(global_position + Vector3.UP * 1.2)
			if distance <= attack_radius * 1.3:
				var dano := int(round(attack_damage * multiplicador_dano_causado))
				if target.has_method(&"receber_ataque"):
					target.receber_ataque(dano, self)
				elif target.has_method(&"take_damage"):
					target.take_damage(dano)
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
	# Distância só no plano: o spawn é gravado no 1º quadro (às vezes ainda caindo) e a NavMesh fica um pouco acima
	# do chão; medida em 3D ela nunca ficava abaixo de 0,5 e o inimigo travava em RETURNING (IA "desligada").
	var distance := Vector2(global_position.x - _spawn_position.x, global_position.z - _spawn_position.z).length()
	# Só reatribui o destino quando muda (reatribuir zera o "caminho terminado"). Caminho terminado = chegou o mais
	# perto que a NavMesh deixa (o spawn pode ficar fora dela, a mais de 0,5 m).
	var novo_destino := not nav_agent.target_position.is_equal_approx(_spawn_position)
	if distance <= 0.5 or (not novo_destino and nav_agent.is_navigation_finished()):
		velocity.x = 0
		velocity.z = 0
		current_state = State.IDLE
		return

	if novo_destino:
		nav_agent.target_position = _spawn_position
	_move_along_path(chase_speed)


## Em IDLE/RETURNING sem alvo, procura o Player dentro da área de detecção. O body_entered só dispara quando ele
## ENTRA na área: depois da leash (alvo zerado com o Player ainda dentro) o inimigo o ignorava até ele sair e voltar.
## Só retoma se o Player estiver a menos de 90% da leash a partir do spawn (senão ficaria indo e voltando: persegue,
## bate na leash, volta, fica em IDLE e persegue de novo).
func _procurar_alvo() -> void:
	if is_instance_valid(target):
		return
	for corpo in detection_area.get_overlapping_bodies():
		if not corpo.is_in_group("player"):
			continue
		if corpo.global_position.distance_to(_spawn_position) > leash_range * 0.9:
			return
		target = corpo
		current_state = State.CHASING
		return

func _on_body_entered(body: Node3D) -> void:
	if current_state == State.MORTO:
		return
	if body.is_in_group("player"):
		target = body
		if current_state == State.ATORDOADO:
			_estado_antes_atordoado = State.CHASING
			return
		if current_state == State.FLINCH:
			_estado_antes_flinch = State.CHASING
			return
		current_state = State.CHASING

func _move_along_path(speed: float) -> void:
	if nav_agent.is_navigation_finished():
		# Sem isso ficava com a última velocidade (empurrando parede/deslizando) com o caminho já terminado.
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var next_path_position := nav_agent.get_next_path_position()
	var direction := (next_path_position - global_position).normalized()
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	
	if direction.length() > 0.01:
		look_at(Vector3(next_path_position.x, global_position.y, next_path_position.z))

func _on_body_exited(body: Node3D) -> void:
	if current_state == State.MORTO:
		return
	if body == target:
		target = null
		if current_state == State.ATORDOADO:
			_estado_antes_atordoado = State.RETURNING
			return
		if current_state == State.FLINCH:
			_estado_antes_flinch = State.RETURNING
			return
		current_state = State.RETURNING   # antes ia pra IDLE — agora tenta voltar ao spawn de verdade

func receber_ataque(amount: int, atacante: Node, ardiloso: bool = false) -> void:
	if atacante is Node3D:
		_ultimo_atacante = atacante
	super.receber_ataque(amount, atacante, ardiloso)


func _on_died() -> void:
	var tem_clipe := anim_player != null and anim_morte != &"" and anim_player.has_animation(anim_morte)
	if not tem_clipe and not ragdoll:
		die()
		return
	_morrer_animado()


## Morte com clipe: para tudo, sai do combate (sem colisão com o Player, fora do lock-on e da bênção), troca a malha
## se houver uma de morte, toca o clipe; no fim dele o corpo pega fogo e some (_on_animacao_terminou → QueimaMorte).
func _morrer_animado() -> void:
	golpe_desativar()
	velocidade_golpe = 0.0
	rastreio = 0.0
	_golpe_atual = -1
	_ataque_atual = null
	_em_critico = false
	target = null
	current_state = State.MORTO
	if _icone_atordoado:
		_icone_atordoado.visible = false
	if _icone_ardiloso:
		_icone_ardiloso.visible = false
	remove_from_group(&"enemy")
	# o corpo do inimigo deixa de colidir com tudo (o Player passa por cima); a raiz fica parada onde morreu
	collision_layer = 0
	collision_mask = 0
	has_gravity = false
	velocity = Vector3.ZERO
	var forma := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if forma:
		forma.set_deferred(&"disabled", true)
	var hurtbox := get_node_or_null(^"Hurtbox")
	if hurtbox:
		hurtbox.set(&"ativa", false)
	detection_area.set_deferred(&"monitoring", false)
	var viva := get_node_or_null(malha_viva) as MeshInstance3D
	var morta := get_node_or_null(malha_morte) as MeshInstance3D
	if viva and morta:
		for s in morta.mesh.get_surface_count():
			var m: Material = viva.get_surface_override_material(mini(s, viva.mesh.get_surface_count() - 1))
			if s == 1 and material_corte:
				m = material_corte
			morta.set_surface_override_material(s, m)
		viva.visible = false
		morta.visible = true
	# #insira aqui o arquivo de áudio (grito/queda da morte)
	if ragdoll and _esqueleto():
		_iniciar_ragdoll()
		return
	anim_player.speed_scale = 1.0
	anim_player.play(anim_morte, 0.15)


## Corpo mole: as peças caem pela física, empurradas para longe de quem matou; sangue no corte; depois queima.
func _iniciar_ragdoll() -> void:
	if anim_player:
		anim_player.pause()   # os ossos sem peça física (pescoço, mãos, ombros) ficam na pose da morte
	var sim := Ragdoll.criar(_esqueleto(), ragdoll_soltos)
	var longe := global_basis.z   # sem atacante: para trás (a frente é −Z)
	if is_instance_valid(_ultimo_atacante):
		longe = global_position - _ultimo_atacante.global_position
	longe.y = 0.0
	longe = longe.normalized() if longe.length() > 0.01 else global_basis.z
	var cima := (longe + Vector3.UP * 0.6) * ragdoll_empurrao_cima
	var baixo := longe * ragdoll_empurrao_baixo
	var impulsos := {}
	for osso in ["Spine", "Chest", "UpperChest", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
			"RightLowerArm"]:
		impulsos[osso] = cima
	for osso in ["Hips", "LeftUpperLeg", "RightUpperLeg"]:
		impulsos[osso] = baixo
	Ragdoll.empurrar(sim, impulsos)
	var tw := create_tween()
	if not ragdoll_soltos.is_empty():   # corpo partido: sangue no corte
		jorrar_sangue(&"Spine")
		jorrar_sangue(&"Hips")
		tw.tween_interval(0.35)
		tw.tween_callback(jorrar_sangue.bind(&"Spine", false))
		tw.tween_interval(maxf(ragdoll_espera - 0.35, 0.0))
	else:
		tw.tween_interval(ragdoll_espera)
	tw.tween_callback(_queimar)


## Faixa de método dos clipes de morte: jato de sangue no osso (ex.: no corte do Sacrificado).
func jorrar_sangue(osso: StringName, para_cima: bool = true) -> void:
	var esq := _esqueleto()
	if esq == null:
		return
	var i := esq.find_bone(osso)
	if i < 0:
		return
	var p := esq.global_transform * esq.get_bone_global_pose(i).origin
	# no ragdoll a pose lida fora do simulador é a da animação parada: vale a peça física do osso
	var fisico := esq.get_node_or_null(NodePath("Ragdoll/Fisico_" + String(osso))) as Node3D
	if fisico:
		p = fisico.global_position
	var dir := Vector3.UP if para_cima else -global_basis.z + Vector3.UP * 0.5
	Faiscas.emitir(self, p, dir, Faiscas.SANGUE)


func _esqueleto() -> Skeleton3D:
	var modelo := get_node_or_null(^"Modelo")
	return modelo.find_child("GeneralSkeleton", true, false) as Skeleton3D if modelo else null


func _queimar() -> void:
	if tempo_queima <= 0.0:
		queue_free()
		return
	var q := QueimaMorte.queimar(self, _esqueleto(), tempo_queima)
	if som_queima:
		SomEfeito.tocar(self, q.centro(), som_queima, volume_queima_db)


## Ao levar dano: pisca branco por um instante, para o golpe ficar visível.
## #insira aqui a animação de levar golpe / o som de impacto
func take_damage(amount: int) -> void:
	amount = int(round(amount * multiplicador_dano_recebido))
	if current_state == State.ATORDOADO:
		# Golpe comum num atordoado: dano normal (sem bônus) e acorda ele. O dano do crítico vem por sofrer_critico.
		super.take_damage(amount)
		if not _em_critico:
			_fim_atordoado()
	else:
		super.take_damage(amount)
		postura.adicionar(amount * postura_por_dano)
		# Postura quebrada (atordoado) tem prioridade sobre o flinch.
		if equilibrio and current_state != State.ATORDOADO and health_component.get_Health() > 0 \
				and equilibrio.levar_golpe():
			_iniciar_flinch()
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
	if current_state == State.MORTO:
		return
	print("%s: postura quebrada!" % name)
	_limpar_aviso()
	if current_state == State.FLINCH:
		# Quebrou a postura no meio do flinch: o atordoamento assume.
		_estado_antes_atordoado = _estado_antes_flinch
		if equilibrio:
			equilibrio.restaurar()
	elif current_state != State.ATORDOADO:
		_estado_antes_atordoado = current_state
	current_state = State.ATORDOADO
	_atordoado_restante = duracao_atordoado
	_icone_atordoado.visible = true
	if som_postura_quebrada:
		SomEfeito.tocar(self, global_position + Vector3.UP * 1.5, som_postura_quebrada, volume_postura_quebrada_db)
	# #insira aqui: animação de atordoado


# --- Crítico (o Player executa num inimigo atordoado) -------------------------------------------------------------

func pode_sofrer_critico() -> bool:
	return current_state == State.ATORDOADO and not _em_critico and health_component.get_Health() > 0


## Começo do crítico: congela o atordoamento até sofrer_critico (ou cancelar_critico).
func iniciar_critico() -> void:
	_em_critico = true
	velocity = Vector3.ZERO


## A lâmina entrou: sangue, sem dano ainda.
## #insira aqui a animação de ser perfurado / o som
func critico_perfurado(atacante: Node) -> void:
	tocar_corte(atacante)
	_piscar()


## A lâmina foi arrancada: o dano do crítico (sem postura nem flinch) e o fim do atordoamento.
func sofrer_critico(dano: int, atacante: Node) -> void:
	_em_critico = false
	if atacante is Node3D:
		_ultimo_atacante = atacante
	print("%s: golpe crítico! (%d)" % [name, dano])
	tocar_corte(atacante)
	_piscar()
	super.take_damage(int(round(dano * multiplicador_dano_recebido)))
	if health_component.get_Health() > 0 and current_state == State.ATORDOADO:
		_fim_atordoado()


## O crítico foi interrompido antes de arrancar a lâmina: o atordoamento volta a correr.
func cancelar_critico() -> void:
	_em_critico = false


func _fim_atordoado() -> void:
	if current_state == State.MORTO:
		return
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


# --- Ataque animado (combo) -------------------------------------------------
# O ritmo do golpe está nos clipes (faixas de método); aqui ficam só as regras.

func _ataque_animado(delta: float, distance: float) -> void:
	if _golpe_atual >= 0:
		# Golpe em andamento: vira só o que o clipe manda (`rastreio`, 0 perto do impacto: dá para escapar rolando
		# para o lado); o avanço vem do clipe.
		if rastreio > 0.0 and is_instance_valid(target):
			_virar_para(target.global_position, rastreio, delta)
		var frente := -global_basis.z
		velocity.x = frente.x * velocidade_golpe
		velocity.z = frente.z * velocidade_golpe
		return
	if distance > attack_radius:
		current_state = State.CHASING
		return
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		var i := _escolher_ataque(distance)
		if i < 0:
			return   # todos em cooldown (ou fora do alcance): espera, encarando o alvo
		_iniciar_ataque(i)


## Vira o corpo (em torno do Y) para `ponto`, no máximo `graus_por_s` graus por segundo.
func _virar_para(ponto: Vector3, graus_por_s: float, delta: float) -> void:
	var para := ponto - global_position
	para.y = 0.0
	if para.length() < 0.1:
		return
	var frente := -global_basis.z
	frente.y = 0.0
	var passo := deg_to_rad(graus_por_s) * delta
	rotate_y(clampf(frente.signed_angle_to(para, Vector3.UP), -passo, passo))


func _iniciar_ataque(i: int) -> void:
	_attack_timer = attack_cooldown
	_cooldown_ataques[i] = ataques[i].cooldown
	_ataque_atual = ataques[i]
	_tocar_golpe(0)


## Sorteio pelo peso entre os ataques fora do cooldown interno e com o alvo no alcance deles. -1 = nenhum.
func _escolher_ataque(distancia: float) -> int:
	_garantir_cooldowns()
	var total := 0.0
	for i in ataques.size():
		if _disponivel(i, distancia):
			total += ataques[i].peso
	if total <= 0.0:
		return -1
	var sorteio := randf() * total
	for i in ataques.size():
		if _disponivel(i, distancia):
			sorteio -= ataques[i].peso
			if sorteio <= 0.0:
				return i
	return -1


func _garantir_cooldowns() -> void:
	if _cooldown_ataques.size() != ataques.size():
		_cooldown_ataques.resize(ataques.size())
		_cooldown_ataques.fill(0.0)


func _disponivel(i: int, distancia: float) -> bool:
	var a := ataques[i]
	if a == null or a.clipes.is_empty() or a.peso <= 0.0 or _cooldown_ataques[i] > 0.0:
		return false
	return distancia >= a.alcance_min and distancia <= _alcance_max(a)


func _alcance_max(a: AtaqueInimigo) -> float:
	return a.alcance_max if a.alcance_max > 0.0 else attack_radius


## Perseguindo: ataques de longe (alcance_min acima do attack_radius, ex.: bote) saem daqui.
func _ataque_de_longe(delta: float, distancia: float) -> bool:
	if anim_player == null or not ataques.any(func(a): return a and a.alcance_min > attack_radius):
		return false   # sem ataque de longe: comportamento de antes (o intervalo só conta parado, atacando)
	_attack_timer = maxf(_attack_timer - delta, 0.0)
	if _attack_timer > 0.0:
		return false
	var i := _escolher_ataque(distancia)
	if i < 0:
		return false
	_virar_e_atacar(i)
	return true


func _virar_e_atacar(i: int) -> void:
	look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
	velocity.x = 0.0
	velocity.z = 0.0
	current_state = State.ATTACKING
	_iniciar_ataque(i)


## O alvo começou a conjurar a Cura: um ataque `pune_cura` fora do cooldown e com o alvo até o alcance_max dele
## sai na hora (ignora o intervalo entre ataques e o alcance_min).
func _punir_cura() -> void:
	if _golpe_atual >= 0 or ataques.is_empty() or anim_player == null or not is_instance_valid(target) \
			or not target.has_method(&"conjurando_cura") or not target.conjurando_cura():
		return
	_garantir_cooldowns()
	var distancia := global_position.distance_to(target.global_position)
	for i in ataques.size():
		var a := ataques[i]
		if a and a.pune_cura and not a.clipes.is_empty() and _cooldown_ataques[i] <= 0.0 \
				and distancia <= _alcance_max(a):
			_virar_e_atacar(i)
			return


func _tocar_golpe(i: int) -> void:
	_golpe_atual = i
	anim_player.speed_scale = 1.0
	anim_player.play(_ataque_atual.clipes[i], 0.15)


func _alvo_no_alcance() -> bool:
	return target != null and is_instance_valid(target) \
		and global_position.distance_to(target.global_position) <= attack_radius * 1.3


## Faixa de método: começo do preparo do golpe. Só ataques ardilosos acendem o brilho vermelho e a caveira.
func ataque_aviso() -> void:
	if _golpe_atual >= 0 and _ataque_atual.ardiloso:
		_iniciar_aviso()
		_mostrar_caveira()


## Caveira (pixel art, gerada por código) sobre a cabeça durante um ataque ardiloso: só dá para esquivar.
## Aparece com um "pop" de escala e some no fim do ataque (_physics_process).
const CAVEIRA := [
	"....XXXXX....",
	"..XXXXXXXXX..",
	".XXXXXXXXXXX.",
	".XXXXXXXXXXX.",
	"XXXXXXXXXXXXX",
	"XXoooXXXoooXX",
	"XXoooXXXoooXX",
	"XXoooXXXoooXX",
	".XXXXXoXXXXX.",
	"..XXXoooXXX..",
	"...XXXXXXX...",
	"...XoXoXoX...",
	"...XXXXXXX...",
]
var _icone_ardiloso: MeshInstance3D
var _tween_caveira: Tween


## Altura do centro da caveira: travado neste inimigo, acima da barra de vida flutuante (a base da barra fica em
## altura_barra_vida; caveira 0,42 m, base ~13 cm acima); sem trava (sem barra), logo acima da cabeça.
func _altura_caveira() -> float:
	var travado: bool = is_instance_valid(target) and target.get(&"alvo_travado") == self
	return altura_barra_vida + (0.34 if travado else -0.2)


func _mostrar_caveira() -> void:
	if _icone_ardiloso == null:
		_icone_ardiloso = _criar_caveira()
		add_child(_icone_ardiloso)
	_icone_ardiloso.visible = true
	_icone_ardiloso.scale = Vector3.ONE * 0.3
	if _tween_caveira:
		_tween_caveira.kill()
	_tween_caveira = create_tween()
	_tween_caveira.tween_property(_icone_ardiloso, ^"scale", Vector3.ONE * 1.3, 0.1)
	_tween_caveira.tween_property(_icone_ardiloso, ^"scale", Vector3.ONE, 0.12)
	if som_ardiloso:
		SomEfeito.tocar(self, _icone_ardiloso.global_position, som_ardiloso, volume_ardiloso_db)


func _criar_caveira() -> MeshInstance3D:
	var osso := Color(0.95, 0.92, 0.84)
	var furo := Color(0.25, 0.0, 0.0)
	var contorno := Color(0.12, 0.0, 0.0)
	var larg: int = CAVEIRA[0].length() + 2   # 1 px de contorno em volta
	var alt: int = CAVEIRA.size() + 2
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in CAVEIRA.size():
		for x in CAVEIRA[y].length():
			var c: String = CAVEIRA[y][x]
			if c != ".":
				img.set_pixel(x + 1, y + 1, osso if c == "X" else furo)
	# contorno escuro: pixel vazio encostado (8 vizinhos) num pixel cheio
	var cheia := img.duplicate() as Image
	for y in alt:
		for x in larg:
			if cheia.get_pixel(x, y).a > 0.0:
				continue
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var vx: int = x + dx
					var vy: int = y + dy
					if vx >= 0 and vy >= 0 and vx < larg and vy < alt and cheia.get_pixel(vx, vy).a > 0.0:
						img.set_pixel(x, y, contorno)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.no_depth_test = true
	material.albedo_texture = ImageTexture.create_from_image(img)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.render_priority = 10
	var quad := QuadMesh.new()
	quad.size = Vector2(larg, alt) * 0.028   # ~0,42 m (era 0,035, reduzida 20% a pedido do Carlos)
	var icone := MeshInstance3D.new()
	icone.name = "IconeArdiloso"
	icone.mesh = quad
	icone.material_override = material
	icone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	icone.position = Vector3.UP * _altura_caveira()
	icone.visible = false
	return icone


## Faixa de método: começa a janela de dano do golpe; liga a hitbox `nome` (ex.: "GarraDireita") com o dano
## do ataque atual (× multiplicador: golpes mais fortes no mesmo ataque, ex.: overhead final do giratório).
## Sem hitbox com esse nome (inimigo ainda sem hitbox), dá o dano por distância.
func golpe_ativar(nome: StringName = &"", multiplicador: float = 1.0) -> void:
	if _golpe_atual < 0:
		return
	var dano := int(round(_ataque_atual.dano * multiplicador * multiplicador_dano_causado))
	var hitbox: Hitbox = _hitboxes.get(nome)
	tocar_swoosh(hitbox.global_position if hitbox else global_position + Vector3.UP * 1.2)
	if hitbox:
		hitbox.ardiloso = _ataque_atual.ardiloso
		hitbox.ativar(dano)
		return
	_limpar_aviso()
	if _alvo_no_alcance():
		if target.has_method(&"receber_ataque"):
			target.receber_ataque(dano, self, _ataque_atual.ardiloso)
		elif target.has_method(&"take_damage"):
			target.take_damage(dano)


## Faixa de método: fim da janela de dano (desliga todas as hitboxes e o brilho do aviso).
## Também chamada pelo código ao cancelar ou terminar o golpe.
func golpe_desativar() -> void:
	for h in _hitboxes.values():
		h.desativar()
	_limpar_aviso()


## Faixa de método: fim do golpe; emenda o próximo clipe do ataque (com a chance_combo dele) se o alvo
## ainda estiver perto.
func ataque_emendar() -> void:
	if _golpe_atual < 0 or _golpe_atual + 1 >= _ataque_atual.clipes.size():
		return
	if _alvo_no_alcance() and randf() < _ataque_atual.chance_combo:
		look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
		_tocar_golpe(_golpe_atual + 1)


## Equilíbrio zerou: interrompe o golpe (hitbox, bote, emenda) e toca o flinch, que não pode ser cancelado.
func _iniciar_flinch() -> void:
	if current_state == State.MORTO:
		return
	if anim_player == null or not anim_player.has_animation(anim_flinch):
		equilibrio.restaurar()   # sem clipe de flinch: não há o que tocar
		return
	golpe_desativar()
	velocidade_golpe = 0.0
	rastreio = 0.0
	_golpe_atual = -1
	_ataque_atual = null
	_estado_antes_flinch = current_state
	current_state = State.FLINCH
	anim_player.speed_scale = 1.0
	anim_player.play(anim_flinch, 0.05)
	# #insira aqui o arquivo de áudio (grunhido / impacto do flinch)


## Fim do clipe de flinch: equilíbrio cheio e volta ao que fazia (perseguir, se ainda tem alvo).
func _fim_flinch() -> void:
	if equilibrio:
		equilibrio.restaurar()
	if target and _estado_antes_flinch != State.RETURNING:
		current_state = State.CHASING
	else:
		current_state = _estado_antes_flinch if _estado_antes_flinch != State.FLINCH else State.IDLE


func _on_animacao_terminou(nome: StringName) -> void:
	if current_state == State.MORTO:
		if nome == anim_morte and not has_node(^"QueimaMorte"):
			_queimar()
		return
	if current_state == State.FLINCH and nome == anim_flinch:
		_fim_flinch()
		return
	if _golpe_atual >= 0 and nome == _ataque_atual.clipes[_golpe_atual]:
		golpe_desativar()
		velocidade_golpe = 0.0
		rastreio = 0.0
		_golpe_atual = -1
		_ataque_atual = null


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
