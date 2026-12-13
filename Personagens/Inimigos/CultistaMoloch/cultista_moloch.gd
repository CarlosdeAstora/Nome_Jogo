# cultista_moloch.gd — Cultista de Moloch (elite, bruto). Herda o Inimigo e acrescenta o ataque de CUSPIR FOGO pela
# boca do ventre (ataque ARDILOSO: brilha antes e não aceita deflect nem bloqueio, só esquiva), comandado pelas faixas
# de método do clipe golpes/fogo (gerar_golpes.gd):
#   mao_soltar() / mao_pegar()  a mão esquerda sai do cabo / volta a ele (o IK da mão esquerda apaga/acende);
#   fogo_cuspir()    sai o jato (partículas + luz) e liga a hitbox Chamas: dano a cada `fogo_intervalo` s em quem
#                    estiver dentro. O jato aponta para onde o PEITO aponta (o clipe torce o tronco da direita para a
#                    esquerda: a varredura) e o corpo ainda vira devagar para o alvo (`fogo_giro`);
#   fogo_parar()     o jato para e a labareda volta ao normal.
# O brilho do aviso (ataque_aviso, do Inimigo) sai quando ele termina de agachar e apaga quando o jato sai.
# Interrompido (atordoado, morte, fim do clipe), o fogo para e a mão volta ao cabo.
#   fogo_som()       (q 11, com o brilho; q 12 já é o ataque_aviso e chaves no mesmo instante se sobrescrevem) toca o som do cuspe (`som_fogo`), que cresce até o jato.
class_name CultistaMoloch
extends Inimigo

@export_group("Cuspir fogo")
@export var caminho_fogo_ventre: NodePath = ^"Modelo/Moloch_Rig/GeneralSkeleton/Peito/FogoVentre"
@export var caminho_ik_mao_esquerda: NodePath = ^"Modelo/Moloch_Rig/GeneralSkeleton/IK_MaoEsquerda"
@export var caminho_rotacao_mao_esquerda: NodePath = ^"Modelo/Moloch_Rig/GeneralSkeleton/RotacaoMaoEsquerda"
## Intervalo (s) entre os danos do jato em quem fica dentro dele (dano por tick = `dano` do ataque).
@export var fogo_intervalo: float = 0.6
## Alcance (m, a partir do centro do corpo) e largura no fim da hitbox do jato.
@export var fogo_alcance: float = 4.5
@export var fogo_largura: float = 2.0
## Graus por segundo que o corpo vira seguindo o alvo enquanto cospe (tracking preguiçoso; 0 = não vira).
@export var fogo_giro: float = 20.0
## Labareda do ventre ao começar o ataque e cuspindo (1 = normal).
@export var fogo_intensidade_inspirar: float = 2.2
@export var fogo_intensidade_cuspir: float = 3.0
@export var fogo_cor_luz: Color = Color(1.0, 0.45, 0.1)
## Velocidade (por s) com que a mão esquerda sai/volta ao cabo (casa com o clipe: ~0,33 s).
@export var mao_velocidade: float = 3.0
## Som do cuspe (fire woosh, 3 s: silêncio até 0,45 s, cresce, pico em 1,35–2,25 s). Toca junto com o brilho (q 12)
## a partir de `som_fogo_inicio`: cresce no aviso e chega ao pico com o jato.
@export var som_fogo: AudioStream = preload("res://Audio/SFX/fogo_cuspe_moloch.mp3")
@export var som_fogo_inicio: float = 0.55
@export var volume_fogo_db: float = 0.0

var _fogo_ventre: FogoVentre
var _ik_mao: SkeletonModifier3D
var _rot_mao: SkeletonModifier3D
var _jato: CPUParticles3D
var _luz_jato: OmniLight3D
var _chamas: Hitbox
var _cuspindo := false
var _mao_solta := false
var _tick := 0.0
var _t := 0.0
var _tween_ventre: Tween
var _som: AudioStreamPlayer3D
var _tween_som: Tween


func _ready() -> void:
	super._ready()   # antes de criar a hitbox: o Inimigo não a lista (o fogo cuida dela)
	_fogo_ventre = get_node_or_null(caminho_fogo_ventre) as FogoVentre
	_ik_mao = get_node_or_null(caminho_ik_mao_esquerda) as SkeletonModifier3D
	_rot_mao = get_node_or_null(caminho_rotacao_mao_esquerda) as SkeletonModifier3D
	_criar_jato()
	_criar_hitbox()
	_som = AudioStreamPlayer3D.new()
	_som.name = "SomFogo"
	_som.stream = som_fogo
	_som.unit_size = 6.0
	_som.max_distance = 40.0
	_som.position = Vector3.UP * 1.3
	add_child(_som)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if current_state == State.MORTO:
		# morto: o jato apaga e a mão esquerda larga o cabo (o machado cai com a direita)
		if _cuspindo:
			_cortar_som()
			fogo_parar()
		_mao_solta = true
		_atualizar_mao(delta)
		return
	if _golpe_atual < 0 and (_cuspindo or _mao_solta):   # clipe interrompido (atordoado...) ou terminado
		if _cuspindo or (_som and _som.playing):
			_cortar_som()
		fogo_parar()
		_mao_solta = false
	_atualizar_mao(delta)
	if not _cuspindo:
		return
	_posicionar_jato()
	_t += delta
	_luz_jato.light_energy = 4.0 * (1.0 + 0.3 * sin(_t * 17.0) + 0.15 * sin(_t * 31.0 + 1.0))
	if fogo_giro > 0.0 and is_instance_valid(target):
		var para := target.global_position - global_position
		para.y = 0.0
		if para.length() > 0.1:
			var frente := -global_basis.z
			frente.y = 0.0
			var ang := frente.signed_angle_to(para, Vector3.UP)
			rotate_y(clampf(ang, -deg_to_rad(fogo_giro) * delta, deg_to_rad(fogo_giro) * delta))
	_tick -= delta
	if _tick <= 0.0:
		_tick = fogo_intervalo
		_chamas._atingidos.clear()   # novo tick: quem continua dentro leva de novo
		for area in _chamas.get_overlapping_areas():
			_chamas._on_area_entered(area)


# --- Faixas de método ------------------------------------------------------------------------------------------------

func mao_soltar() -> void:
	if _golpe_atual < 0:
		return
	_mao_solta = true
	_animar_ventre(fogo_intensidade_inspirar, 0.6)   # a labareda cresce enquanto ele se prepara


func mao_pegar() -> void:
	_mao_solta = false


## Faixa de método (q 12, junto com o brilho): o som cresce no aviso e estoura com o jato.
func fogo_som() -> void:
	if _golpe_atual < 0 or _som == null or som_fogo == null:
		return
	if _tween_som:
		_tween_som.kill()
	_som.volume_db = volume_fogo_db
	_som.play(som_fogo_inicio)


## Ataque interrompido: o som apaga rápido (no fim normal ele decai sozinho, junto com o jato).
func _cortar_som() -> void:
	if _som == null or not _som.playing:
		return
	if _tween_som:
		_tween_som.kill()
	_tween_som = create_tween()
	_tween_som.tween_property(_som, ^"volume_db", -40.0, 0.25)
	_tween_som.tween_callback(_som.stop)


func fogo_cuspir() -> void:
	if _golpe_atual < 0 or _ataque_atual == null:
		return
	_limpar_aviso()
	_cuspindo = true
	_tick = fogo_intervalo   # o 1º dano vem pela entrada na área (area_entered), os seguintes pelos ticks
	_t = 0.0
	_posicionar_jato()
	_jato.restart()
	_jato.emitting = true
	_luz_jato.visible = true
	_chamas.ardiloso = _ataque_atual.ardiloso
	_chamas.ativar(int(round(_ataque_atual.dano * multiplicador_dano_causado)))
	_animar_ventre(fogo_intensidade_cuspir, 0.1)


func fogo_parar() -> void:
	var estava := _cuspindo
	_cuspindo = false
	if _jato:
		_jato.emitting = false
	if _luz_jato:
		_luz_jato.visible = false
	if _chamas:
		_chamas.desativar()
	if estava or (_fogo_ventre and _fogo_ventre.intensidade > 1.0):
		_animar_ventre(1.0, 0.8)


# --- Montagem e auxiliares (tudo por código) --------------------------------------------------------------------------

func _atualizar_mao(delta: float) -> void:
	var alvo := 0.0 if _mao_solta else 1.0
	for m in [_ik_mao, _rot_mao]:
		if m and m.influence != alvo:
			m.influence = move_toward(m.influence, alvo, mao_velocidade * delta)


func _animar_ventre(alvo: float, duracao: float) -> void:
	if _fogo_ventre == null:
		return
	if _tween_ventre:
		_tween_ventre.kill()
	_tween_ventre = create_tween()
	_tween_ventre.tween_property(_fogo_ventre, ^"intensidade", alvo, duracao)


## Direção do jato: a frente do osso do peito (FogoVentre está nele), no plano do chão. No repouso coincide com a
## frente do corpo; o clipe torce o tronco e o jato varre junto.
func _direcao_jato() -> Vector3:
	var d := -global_basis.z
	if _fogo_ventre:
		d = _fogo_ventre.global_basis * Vector3(0, 0, 1)
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else -global_basis.z


## O jato nasce na boca do ventre e sai na direção do peito (um pouco para baixo, para pegar o peito do Player);
## a hitbox gira junto (fica no centro do corpo, apontada para o mesmo lado).
func _posicionar_jato() -> void:
	var boca := _fogo_ventre.global_position if _fogo_ventre else global_position + Vector3.UP * 1.35
	var d := _direcao_jato()
	var base := Basis.looking_at(d, Vector3.UP)
	_jato.global_transform = Transform3D(base, boca + d * 0.25)
	_luz_jato.global_position = boca + d * 1.5
	_chamas.global_transform = Transform3D(base, global_position)


func _criar_jato() -> void:
	_jato = CPUParticles3D.new()
	_jato.name = "JatoFogo"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	_jato.mesh = quad
	_jato.amount = 160
	_jato.lifetime = 0.6
	_jato.emitting = false
	_jato.local_coords = false            # o jato fica para trás quando ele varre (arco de fogo)
	_jato.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_jato.emission_sphere_radius = 0.08
	_jato.direction = Vector3(0, -0.08, -1)
	_jato.spread = 10.0
	_jato.initial_velocity_min = 6.0
	_jato.initial_velocity_max = 8.0
	_jato.damping_min = 2.5
	_jato.damping_max = 3.5
	_jato.gravity = Vector3(0, 1.2, 0)    # chamas sobem um pouco no fim
	_jato.scale_amount_min = 0.8
	_jato.scale_amount_max = 1.3
	var crescer := Curve.new()
	crescer.add_point(Vector2(0.0, 0.5))
	crescer.add_point(Vector2(0.5, 1.6))
	crescer.add_point(Vector2(1.0, 2.4))
	_jato.scale_amount_curve = crescer
	var rampa := Gradient.new()
	rampa.offsets = PackedFloat32Array([0.0, 0.2, 0.55, 0.85, 1.0])
	rampa.colors = PackedColorArray([Color(1.0, 0.95, 0.65, 1.0), Color(1.0, 0.6, 0.12, 1.0),
			Color(0.9, 0.22, 0.04, 0.8), Color(0.35, 0.06, 0.02, 0.4), Color(0.1, 0.02, 0.01, 0.0)])
	_jato.color_ramp = rampa
	add_child(_jato)
	_luz_jato = OmniLight3D.new()
	_luz_jato.name = "LuzJato"
	_luz_jato.light_color = fogo_cor_luz
	_luz_jato.omni_range = 6.0
	_luz_jato.shadow_enabled = false
	_luz_jato.visible = false
	add_child(_luz_jato)


## Hitbox do jato: dois trechos, estreito perto da boca e largo no fim (apontada por _posicionar_jato).
func _criar_hitbox() -> void:
	_chamas = Hitbox.new()
	_chamas.name = "Chamas"
	_chamas.dono = self
	_chamas.collision_layer = 0
	_chamas.collision_mask = 4   # hurtbox do Player (camada 3)
	var meio := fogo_alcance * 0.45
	for trecho in [[0.4, meio, fogo_largura * 0.55], [meio, fogo_alcance, fogo_largura]]:
		var forma := CollisionShape3D.new()
		var caixa := BoxShape3D.new()
		caixa.size = Vector3(trecho[2], 1.4, trecho[1] - trecho[0])
		forma.shape = caixa
		forma.position = Vector3(0, 1.2, -(trecho[0] + trecho[1]) * 0.5)
		_chamas.add_child(forma)
	add_child(_chamas)
