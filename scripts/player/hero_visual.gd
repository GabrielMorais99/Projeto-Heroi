class_name HeroVisual
extends Node3D
## Modelo animado do protagonista (VRM) no lugar da cápsula.
## Só observa o PlayerController (sinais e estado público); não muda a lógica de jogo.
## O VRM olha para +Z e o jogo usa -Z como frente: este nó entra girado 180° na cena.

const LIBRARY: StringName = &"p"

@export var model_scene: PackedScene
@export var animations: AnimationLibrary
## Biblioteca de animações capturadas, convertida por retarget_mixamo.gd (fora do repositório).
@export_file("*.res") var mocap_moves: String = "res://assets/models/protagonista/hero_mixamo.res"
## Biblioteca gravada por tools/bake_hero_moves.gd.
@export_file("*.res") var saved_moves: String = "res://assets/models/protagonista/hero_moves.res"
## Golpe (AttackData.id) -> animação da biblioteca.
@export var attack_animations: Dictionary[StringName, StringName] = {
	&"sword_light_1": &"p/Sword_Regular_A",
	&"sword_light_2": &"p/Sword_Regular_B",
	&"sword_light_3": &"p/Sword_Regular_C",
	&"sword_heavy": &"p/Sword_Attack",
	&"dimension_cut": &"p/Sword_Attack",
	&"light_1": &"m/side_kick",
	&"light_2": &"m/front_kick",
	&"light_3": &"m/roundhouse_kick",
	&"heavy_1": &"m/high_kick",
	&"launcher": &"m/spin_back_kick",
	&"air_light_1": &"x/FlyingKnee",
	&"air_light_2": &"x/FrontKick",
	&"air_heavy": &"x/DiveKick",
}
## Instante (s) do impacto nas animações convertidas; as feitas à mão trazem o seu.
@export var attack_impacts: Dictionary[StringName, float] = {
	&"p/Sword_Regular_A": 0.267,
	&"p/Sword_Regular_B": 0.267,
	&"p/Sword_Regular_C": 0.767,
	&"p/Sword_Attack": 0.367,
	&"p/Punch_Jab": 0.22,
	&"p/Punch_Cross": 0.3,
	&"m/side_kick": 0.62,
	&"m/front_kick": 0.95,
	&"m/roundhouse_kick": 0.95,
	&"m/high_kick": 0.65,
	&"m/spin_back_kick": 0.9,
	&"m/low_kick": 0.55,
}
@export var idle_animation: StringName = &"m/stand_idle"
## Esquivas capturadas: animação -> instante (s) em que o corpo começa a sair da linha.
@export var dodge_animations: Dictionary[StringName, float] = {
	&"m/dodge_right": 0.3,
	&"m/dodge_retreat": 0.25,
	&"m/dodge_advance": 0.3,
}
## Velocidade da preparação dos golpes capturados (1 = natural).
@export var windup_play_speed: float = 1.3
@export var walk_animation: StringName = &"p/Walk_Formal"
@export var jog_animation: StringName = &"p/Jog_Fwd"
@export var land_animation: StringName = &"p/Jump_Land"
@export var sprint_animation: StringName = &"p/Sprint"
@export var air_animation: StringName = &"p/Jump"
@export var jump_animation: StringName = &"p/Jump_Start"
## Pulo correndo: cambalhota para a frente.
@export var flip_animation: StringName = &"x/FrontFlip"
@export var flip_min_speed: float = 3.0
@export var hit_animation: StringName = &"p/Hit_Chest"
## Fluidez: tempo de mistura entre animações (s) e limites de velocidade dos golpes.
@export var blend_time: float = 0.22
@export var action_blend: float = 0.14
## Saída dos golpes: tempo de mistura de volta à locomoção (s).
@export var action_fade_out: float = 0.28
@export var windup_speed_max: float = 2.2
@export var follow_speed_min: float = 0.75
@export var follow_speed_max: float = 1.25
## Estalo de dedos (pose por cima da animação): subida, espera, estalo, permanência e descida, em segundos.
@export var snap_raise: float = 0.07
@export var snap_click: float = 0.04
@export var snap_hold: float = 0.4
@export var snap_lower: float = 0.2
@export var snap_spark_color: Color = Color(0.6, 0.95, 1.0)
## Cor da ruptura na tela nos estalos de poder: roxo azulado.
@export var snap_rift_color: Color = Color(0.58, 0.48, 1.0)
@export var snap_spark_size: float = 0.5
## Traços em arco que giram em volta do herói no estalo (azul-violeta, na paleta do estalo).
@export var snap_swirl_color: Color = Color(0.62, 0.72, 1.0, 0.85)
@export var snap_swirl_count: int = 2
## Braços baixos: quanto a pose de mão no bolso pesa sobre as animações capturadas (0 a 1).
@export_range(0.0, 1.0) var pocket_weight: float = 0.8
## A cada quantos desvios ele apara o golpe com as costas da mão (0 desliga).
@export var deflect_every: int = 4
## Toureiro: a cada quantos desvios ele conduz o atacante para passar direto (0 desliga),
## e a que distância do herói o atacante vai parar, já do outro lado.
@export var matador_every: int = 5
@export var matador_distance: float = 2.0
## Descanso: depois deste tempo parado (s), ele se agacha à vontade. 0 desliga (desligado:
## o agachamento parado ficava estranho).
@export var rest_after: float = 0.0
@export var rest_animation: StringName = &"p/Crouch_Idle"
## Depois de um combo deste tamanho, ajeita o colarinho.
@export var collar_after_combo: int = 4
@export var taunt_key: Key = KEY_T
## Espada parada: giro (graus, nos eixos da mão) que abaixa a ponta e a abre para fora do corpo,
## para ela aparecer com a câmera atrás. Nos golpes de espada o giro volta a zero.
@export var sword_rest_tilt: Vector3 = Vector3(-25.0, -65.0, 0.0)
## Transformação: cabelo branco, com o estalo da Pausa. Liga e desliga nesta tecla.
@export var transform_key: Key = KEY_V
## Segundo pulo (no ar): cambalhota capturada, a partir deste instante da animação.
@export var air_flip_animation: StringName = &"m/front_flip"
@export var air_flip_start: float = 0.35
## Parado, o herói joga uma ficha para o alto de tempos em tempos (segundos).
@export var token_wait_min: float = 3.0
@export var token_wait_max: float = 6.0
@export var token_height: float = 0.55
@export var token_flight: float = 0.75
@export var token_color: Color = Color(1.0, 0.78, 0.2)
## Modo Desenho: espessura do herói (1 = normal) na direção da câmera.
@export var paper_thickness: float = 0.06
## Dentro da parede: quanto o desenho recua do centro do herói até a superfície (m).
@export var wall_inset: float = 0.37
## No chão: quanto o desenho deitado recua (m, para o centro do corpo cair no herói) e
## quanto fica acima do piso para não piscar com ele.
@export var floor_lie_back: float = 0.9
@export var floor_lift: float = 0.03
## Giro (graus, em torno do braço) que desvira as mãos das animações convertidas.
@export var hand_twist: float = 90.0
## Esquiva com dash: a cada tantos desvios ele some para o lado e volta (metros, segundos).
@export var dodge_dash_every: int = 3
## Duração da esquiva capturada (s); mais longa fica mais solta, mais curta mais seca.
@export var dodge_duration: float = 0.45
@export var dodge_dash_distance: float = 1.3
@export var dodge_dash_time: float = 0.07
@export var dodge_dash_away: float = 0.14
## Dash: o herói some e deixa um rastro de imagens que se apagam.
@export var dash_hides_model: bool = true
@export var dash_ghost_interval: float = 0.03
@export var dash_ghost_duration: float = 0.3
@export var dash_ghost_color: Color = Color(0.45, 0.92, 1.0, 0.7)
## Velocidade natural (m/s) de cada ciclo: a do pé apoiado no clipe "no lugar", já na escala
## do modelo. São os pontos da mistura da locomoção; a passada só muda de ritmo fora deles.
@export var walk_reference_speed: float = 1.07
@export var jog_reference_speed: float = 5.9
@export var sprint_reference_speed: float = 8.3
## Abaixo desta velocidade (m/s), e sem segurar a corrida, ele anda de mãos nos bolsos.
@export var walk_max_speed: float = 3.0
## Limites da escala da passada (velocidade / velocidade natural da mistura).
@export var stride_scale_min: float = 0.45
@export var stride_scale_max: float = 1.4
## Quanto o clipe que domina a mistura manda na passada entre dois pontos, por trecho
## (caminhada-trote, trote-corrida); 1 = média simples pelos pesos. Ver _natural_speed.
@export var stride_blend_power: PackedFloat32Array = [2.0, 1.0]
## Abaixo desta velocidade (m/s) ele fica parado (idle, fora da mistura); troca em `idle_blend_time` s.
@export var idle_speed: float = 0.15
@export var idle_blend_time: float = 0.15
## Filtro da velocidade que vai para a mistura (s): só tira o tremor da física.
@export var loco_filter_time: float = 0.03
## Tempo (s) para as mãos entrarem ou saírem dos bolsos.
@export var pocket_blend_time: float = 0.15
## Pouso: abaixo desta velocidade (m/s) é parado (clipe de pouso); acima, só o quadril afunda.
@export var land_still_speed: float = 0.5
## Queda mais lenta que isto (m/s) é o chão piscando (meio-fio, crista de rampa): sem pouso.
@export var land_min_speed: float = 2.0
## Velocidade de queda (m/s) do pouso leve e do pesado: o pouso cresce entre as duas.
@export var land_soft_speed: float = 4.0
@export var land_hard_speed: float = 14.0
## Pouso parado: início no clipe (s), duração (s, do leve ao pesado) e ritmo.
@export var land_start: float = 0.08
@export var land_duration_min: float = 0.18
@export var land_duration_max: float = 0.35
@export var land_play_speed: float = 1.2
## Pouso andando ou correndo: quanto o quadril afunda (m, do leve ao pesado).
@export var land_dip_min: float = 0.06
@export var land_dip_max: float = 0.10
## Molas do VRM em tempo de execução (o asset importado fica como está). As cadeias são
## separadas pelo nome das juntas: aba do paletó e cabelo.
@export var coat_joint_tag: String = "CoatSkirt"
@export var coat_gravity: float = 0.3
@export var coat_drag: float = 0.35
@export var coat_stiffness: float = 0.5
@export var hair_joint_tag: String = "HairJoint"
@export var hair_gravity: float = 0.1
@export var hair_stiffness: float = 0.55
## Acima desta fração da velocidade máxima o herói usa a corrida.
@export_range(0.0, 1.0) var sprint_threshold: float = 0.6
## Malha da cápsula antiga: o controlador pisca o dano nela; copiamos para o modelo.
@export var flash_source: GeometryInstance3D

var _player: PlayerController
var _player_animations: AnimationPlayer
## Árvore de animação: locomoção misturada pela velocidade, estados de ar e descanso, e os
## golpes como um disparo por cima, com entrada e saída suaves.
var _tree: AnimationTree
var _shot: AnimationNodeOneShot
var _action_node: AnimationNodeAnimation
var _base_state: StringName = &"loco"
## No chão: parado (idle) ou andando (mistura da locomoção).
var _ground_state: StringName = &"idle"
var _loco_speed: float = 0.0
var _lean: HeroLean
var _meshes: Array[GeometryInstance3D] = []
var _action_left: float = 0.0
## Golpe em curso: nome da animação, tempo decorrido e os dois trechos (até o impacto e depois).
var _action_name: StringName
var _action_time: float = 0.0
var _action_startup: float = 0.0
var _action_follow_speed: float = 1.0
var _flash: Material
var _model: Node3D
var _snap_pose: HeroHandPose
var _snap_tween: Tween
var _token_pose: HeroHandPose
var _dodge_pose: HeroHandPose
var _dodge_count: int = 0
var _dodge_tween: Tween
var _last_dodge_ghost_msec: int = -100000
var _last_position: Vector3
var _sword: Node3D
var _sword_tween: Tween
var _blade_midpoint: float
var _sword_drawn: bool = false
var _cut_sign: float = -1.0
var _paper: bool = false
var _pockets: Array[HeroHandPose] = []
var _gesture_pose: HeroHandPose
var _gesture_tween: Tween
var _last_combo: int = 0
var _last_attacker: Node3D
var transformed: bool = false
var _hair: MeshInstance3D
var _white_hair: ShaderMaterial
var _transform_serial: int = 0
var _was_airborne: bool = false
var _hand_twist: HeroBoneOffset
var _paper_material: ShaderMaterial
var _swirl_shader: Shader
var _snap_kind: StringName = &""
var _rest_basis: Basis
var _token_tween: Tween
var _token: MeshInstance3D
## Fase do voo da ficha: 0 = saiu da mão, 1 = voltou.
var _token_air: float = 0.0
var _idle_time: float = 0.0
var _token_wait: float = 3.0
## Pontos presos às mãos: [direita, esquerda].
var _palms: Array[Node3D] = []
var _fingertips: Array[Node3D] = []

const SNAP_PINCH: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 35, 55), &"LowerArm": Vector3(0, -20, -135), &"Hand": Vector3(0, 0, 0),
	&"ThumbMetacarpal": Vector3(45, -20, 0), &"ThumbProximal": Vector3(20, 0, 0),
	&"IndexProximal": Vector3(0, 0, 25), &"IndexIntermediate": Vector3(0, 0, 30), &"IndexDistal": Vector3(0, 0, 15),
	&"MiddleProximal": Vector3(0, 0, 55), &"MiddleIntermediate": Vector3(0, 0, 70), &"MiddleDistal": Vector3(0, 0, 30),
	&"RingProximal": Vector3(0, 0, 80), &"RingIntermediate": Vector3(0, 0, 90), &"RingDistal": Vector3(0, 0, 40),
	&"LittleProximal": Vector3(0, 0, 85), &"LittleIntermediate": Vector3(0, 0, 90), &"LittleDistal": Vector3(0, 0, 40),
}
const SNAP_CLICK: Dictionary[StringName, Vector3] = {
	&"Hand": Vector3(0, 0, 10), &"ThumbMetacarpal": Vector3(30, 10, 0),
	&"IndexProximal": Vector3(0, 0, 10), &"IndexIntermediate": Vector3(0, 0, 15), &"IndexDistal": Vector3(0, 0, 5),
	&"MiddleProximal": Vector3(0, 0, 90), &"MiddleIntermediate": Vector3(0, 0, 95), &"MiddleDistal": Vector3(0, 0, 45),
}
## Mão à frente, palma para cima, ficha apoiada nos dedos com o polegar por baixo.
const TOKEN_HOLD: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 20, 72), &"LowerArm": Vector3(180, 95, 0), &"Hand": Vector3(0, 0, 0),
	&"ThumbMetacarpal": Vector3(35, -25, 0), &"ThumbProximal": Vector3(25, 0, 0),
	&"IndexProximal": Vector3(0, 0, 35), &"IndexIntermediate": Vector3(0, 0, 50), &"IndexDistal": Vector3(0, 0, 25),
	&"MiddleProximal": Vector3(0, 0, 50), &"MiddleIntermediate": Vector3(0, 0, 60), &"MiddleDistal": Vector3(0, 0, 30),
	&"RingProximal": Vector3(0, 0, 60), &"RingIntermediate": Vector3(0, 0, 70), &"RingDistal": Vector3(0, 0, 35),
	&"LittleProximal": Vector3(0, 0, 65), &"LittleIntermediate": Vector3(0, 0, 75), &"LittleDistal": Vector3(0, 0, 35),
}
## Desvio da Presciência, sem sair do lugar: o tronco some da linha do golpe e a cabeça
## continua olhando o inimigo. Com `left`, o gesto espelha para o outro lado.
const DODGE_SIDE: Dictionary[StringName, Vector3] = {
	&"Spine": Vector3(0, -12, 20), &"Chest": Vector3(0, -8, 16), &"UpperChest": Vector3(0, -6, 12),
	&"Neck": Vector3(0, 12, -18), &"Head": Vector3(0, 12, -20),
}
## Braço solto ao lado do corpo, mão na altura do bolso. As animações capturadas vêm com
## guarda de luta; o herói luta de braços baixos, então esta pose entra por cima delas.
const POCKET_ARM: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(14, 0, 74), &"LowerArm": Vector3(0, 48, 0), &"Hand": Vector3(0, 0, 0),
	&"ThumbMetacarpal": Vector3(25, -15, 0),
	&"IndexProximal": Vector3(0, 0, 50), &"IndexIntermediate": Vector3(0, 0, 55), &"IndexDistal": Vector3(0, 0, 30),
	&"MiddleProximal": Vector3(0, 0, 55), &"MiddleIntermediate": Vector3(0, 0, 60), &"MiddleDistal": Vector3(0, 0, 30),
	&"RingProximal": Vector3(0, 0, 60), &"RingIntermediate": Vector3(0, 0, 60), &"RingDistal": Vector3(0, 0, 30),
	&"LittleProximal": Vector3(0, 0, 60), &"LittleIntermediate": Vector3(0, 0, 60), &"LittleDistal": Vector3(0, 0, 30),
}
## Aparar com as costas da mão: antebraço sobe à frente do rosto (A) e a mão varre para fora (B).
const DEFLECT_A: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 40, 50), &"LowerArm": Vector3(0, -15, -125), &"Hand": Vector3(0, 0, 10),
}
const DEFLECT_B: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 0, 42), &"LowerArm": Vector3(0, -55, -105), &"Hand": Vector3(0, 0, -30),
}
## Ajeitar o colarinho: mão sobe ao pescoço (A) e dá um puxão curto (B).
const COLLAR_A: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 48, 48), &"LowerArm": Vector3(-90, 138, 0), &"Hand": Vector3(0, 0, 0),
	&"IndexProximal": Vector3(0, 0, 60), &"IndexIntermediate": Vector3(0, 0, 70),
	&"MiddleProximal": Vector3(0, 0, 70), &"MiddleIntermediate": Vector3(0, 0, 80),
	&"RingProximal": Vector3(0, 0, 80), &"RingIntermediate": Vector3(0, 0, 85),
	&"LittleProximal": Vector3(0, 0, 85), &"LittleIntermediate": Vector3(0, 0, 85),
}
const COLLAR_B: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 44, 54), &"Hand": Vector3(0, 0, 18),
}
## Provocação: braço estendido à frente, palma para cima (A), dedos chamando (B).
const BECKON_A: Dictionary[StringName, Vector3] = {
	&"UpperArm": Vector3(0, 80, 18), &"LowerArm": Vector3(180, 12, 0), &"Hand": Vector3(0, 0, -12),
	&"IndexProximal": Vector3(0, 0, 8), &"IndexIntermediate": Vector3(0, 0, 8),
	&"MiddleProximal": Vector3(0, 0, 8), &"MiddleIntermediate": Vector3(0, 0, 8),
	&"RingProximal": Vector3(0, 0, 10), &"RingIntermediate": Vector3(0, 0, 10),
	&"LittleProximal": Vector3(0, 0, 12), &"LittleIntermediate": Vector3(0, 0, 12),
}
const BECKON_B: Dictionary[StringName, Vector3] = {
	&"Hand": Vector3(0, 0, 20),
	&"IndexProximal": Vector3(0, 0, 75), &"IndexIntermediate": Vector3(0, 0, 80),
	&"MiddleProximal": Vector3(0, 0, 80), &"MiddleIntermediate": Vector3(0, 0, 85),
	&"RingProximal": Vector3(0, 0, 80), &"RingIntermediate": Vector3(0, 0, 85),
	&"LittleProximal": Vector3(0, 0, 80), &"LittleIntermediate": Vector3(0, 0, 85),
}
const TOKEN_FLICK: Dictionary[StringName, Vector3] = {
	&"Hand": Vector3(0, 0, -20), &"ThumbMetacarpal": Vector3(-10, 5, 0), &"ThumbProximal": Vector3(-10, 0, 0),
}
var _ghost_left: float = 0.0


func _ready() -> void:
	_player = owner as PlayerController
	if not model_scene or not animations or not _player:
		push_warning("HeroVisual sem modelo, animações ou PlayerController.")
		set_process(false)
		return
	_model = model_scene.instantiate() as Node3D
	_tune_springs(_model)
	add_child(_model)
	var model := _model
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hands := HeroBoneOffset.new()
	hands.name = &"HandTwist"
	for side: String in ["Left", "Right"]:
		hands.offsets[StringName(side + "LowerArm")] = Vector3(hand_twist * 0.5, 0, 0)
		hands.offsets[StringName(side + "Hand")] = Vector3(hand_twist * 0.5, 0, 0)
	skeleton.add_child(hands)
	_hand_twist = hands
	var root_lock := HeroRootLock.new()
	root_lock.name = &"RootLock"
	skeleton.add_child(root_lock)
	# Peso no corpo: depois do RootLock (pés já fora do chão) e antes das poses de mão.
	_lean = HeroLean.new()
	_lean.name = &"HeroLean"
	skeleton.add_child(_lean)
	_dodge_pose = _add_hand_pose(skeleton, &"DodgePose", DODGE_SIDE, {})
	_player.prescience_dodged.connect(_on_prescience_dodged)
	_last_position = _player.global_position
	for left: bool in [false, true]:
		var pocket := _add_hand_pose(skeleton, &"PocketLeft" if left else &"PocketRight", POCKET_ARM, {})
		pocket.left = left
		_pockets.append(pocket)
	_gesture_pose = _add_hand_pose(skeleton, &"GesturePose", DEFLECT_A, DEFLECT_B)
	_player.combo_changed.connect(_on_combo_changed)
	_player.dodged_attacker.connect(func(attacker: Node3D) -> void: _last_attacker = attacker)
	_token_pose = _add_hand_pose(skeleton, &"TokenPose", TOKEN_HOLD, TOKEN_FLICK)
	_snap_pose = _add_hand_pose(skeleton, &"SnapPose", SNAP_PINCH, SNAP_CLICK)
	for side: String in ["Right", "Left"]:
		var mirror := -1.0 if side == "Left" else 1.0
		_palms.append(_add_hand_point(skeleton, side, Vector3(-0.085 * mirror, -0.03, 0.01)))
		_fingertips.append(_add_hand_point(skeleton, side, Vector3(-0.12 * mirror, -0.03, 0.01)))
	_token = _make_token()
	_token_wait = token_wait_min
	_player_animations = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_player_animations.add_animation_library(LIBRARY, animations)
	# Animações capturadas (chutes, esquivas, cambalhotas), convertidas do Mixamo.
	if ResourceLoader.exists(mocap_moves):
		_player_animations.add_animation_library(&"m", load(mocap_moves) as AnimationLibrary)
	# Golpes e esquivas: a biblioteca salva (editável no Godot) vale; sem ela, gera na hora.
	var moves := load(saved_moves) as AnimationLibrary if ResourceLoader.exists(saved_moves) else null
	_player_animations.add_animation_library(&"x", moves if moves else HeroMoves.build(skeleton, hand_twist))
	_build_tree(model)
	for mesh: Node in model.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(mesh as GeometryInstance3D)
	_make_sword(skeleton)
	_player.sword_changed.connect(_on_sword_changed)
	_player.dimension_cut.connect(_on_dimension_cut)
	_player.jumped.connect(_on_jumped)
	_rest_basis = transform.basis
	_paper_material = ShaderMaterial.new()
	_paper_material.shader = preload("res://shaders/paper_hero.gdshader")
	_player.paper_changed.connect(_on_paper_changed)
	_player.reality_snap.connect(func(kind: StringName) -> void:
		if _player.sword and kind == _player.sword.id:
			return
		if kind not in [&"pick", &"transform", &"revert", &"dimension_cut", &"sword_break"]:
			_snap_kind = kind
			_play_snap())
	_player.landed.connect(_on_landed)
	_player.dashed.connect(_on_dashed)
	_player.dash_ended.connect(_on_dash_ended)
	var attacks := _player.get_node(^"AttackRunner") as AttackRunner
	attacks.attack_started.connect(_on_attack_started)
	attacks.attack_ended.connect(_on_attack_ended)
	(_player.get_node(^"Hurtbox") as Hurtbox).hit_received.connect(_on_hit_received)
	# Os @onready do PlayerController ainda não existem aqui (filho fica pronto antes do pai).
	(_player.get_node(^"EditCaster") as EditCaster).edit_cast.connect(_on_edit_cast)
	Dimension.shift_performed.connect(func() -> void:
		_snap_kind = &"shift"
		_play_snap())


func _on_paper_changed(active: bool) -> void:
	_paper = active
	_sword.visible = not active and (_sword_drawn or (_sword_tween != null and _sword_tween.is_running()))
	_flash = null
	for mesh in _meshes:
		mesh.material_overlay = _paper_material if active else null


## Modo Desenho: o corpo fica chapado como uma folha virada para a câmera, no mundo 3D.
func _update_paper() -> void:
	var camera := get_viewport().get_camera_3d()
	if not _paper or not camera:
		if transform.basis != _rest_basis:
			transform.basis = _rest_basis
		if position != Vector3.ZERO:
			position = Vector3.ZERO
		return
	var base := get_parent_node_3d().global_basis * _rest_basis
	# No chão (fora da parede) ele vira uma pintura deitada no piso, como na parede: a
	# cabeça aponta para onde ele anda e o rosto fica para cima. No ar, folha virada
	# para a câmera.
	if not _player.wall_mode and _player.is_on_floor():
		var forward := _player.facing_direction
		forward.y = 0.0
		if forward.is_zero_approx():
			return
		forward = forward.normalized()
		# De perfil no papel: a cabeça aponta para o "cima" do desenho e a frente para um dos
		# lados, para os chutes saírem para o lado, dentro do plano. A largura do corpo é o
		# eixo achatado.
		var side := _player.paper_side * (1.0 if forward.dot(_player.paper_side) >= 0.0 else -1.0)
		var upright := Basis(forward, Vector3.UP, forward.cross(Vector3.UP))
		var drawn := Basis(side, _player.paper_up, side.cross(_player.paper_up))
		global_basis = _flatten(Vector3.UP) * (drawn * upright.inverse() * base)
		global_position = _player.global_position + Vector3.UP * floor_lift
		return
	# Dentro da parede ele é uma pintura na superfície; fora, uma folha virada para a câmera.
	var normal := _player.wall_normal if _player.wall_mode else -camera.global_basis.z
	normal.y = 0.0
	if normal.is_zero_approx():
		return
	normal = normal.normalized()
	if _player.wall_mode:
		global_position = _player.global_position - normal * wall_inset
	elif position != Vector3.ZERO:
		position = Vector3.ZERO
	global_basis = _flatten(normal) * base


## Achata ao longo de `normal`, mantendo `paper_thickness` da espessura.
func _flatten(normal: Vector3) -> Basis:
	var keep := 1.0 - paper_thickness
	return Basis(
			Vector3.RIGHT - normal * (keep * normal.x),
			Vector3.UP - normal * (keep * normal.y),
			Vector3.BACK - normal * (keep * normal.z))


func _add_hand_pose(skeleton: Skeleton3D, pose_name: StringName, a: Dictionary[StringName, Vector3],
		b: Dictionary[StringName, Vector3]) -> HeroHandPose:
	var pose := HeroHandPose.new()
	pose.name = pose_name
	pose.pose_a = a
	pose.pose_b = b
	pose.influence = 0.0
	skeleton.add_child(pose)
	return pose


## Ponto preso à mão; `offset` é em metros, nos eixos do esqueleto em repouso.
func _add_hand_point(skeleton: Skeleton3D, side: String, offset: Vector3) -> Node3D:
	var bone := skeleton.find_bone(side + "Hand")
	var attachment := BoneAttachment3D.new()
	attachment.name = side + "HandPoint"
	skeleton.add_child(attachment)
	attachment.bone_idx = bone
	var point := Node3D.new()
	attachment.add_child(point)
	var rest := skeleton.get_bone_global_rest(bone)
	point.position = rest.affine_inverse() * (rest.origin + offset)
	return point


func _make_sword(skeleton: Skeleton3D) -> void:
	_sword = Node3D.new()
	_sword.name = &"Sword"
	var grip := Node3D.new()
	_palms[0].add_child(grip)
	grip.add_child(_sword)
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("RightHand"))
	grip.basis = rest.basis.inverse()
	_sword.hide()


func hand_position() -> Vector3:
	if _palms.is_empty():
		return get_parent_node_3d().to_global(Vector3(0.32, 0.95, -0.25))
	return _palms[0].global_position


func prepare_sword_snap(kind: StringName) -> float:
	if not _snap_pose:
		return 0.0
	_snap_kind = kind
	_play_snap(true)
	return snap_raise + 0.03


func _on_sword_changed(data: SwordData) -> void:
	if not data:
		var fx := _player.get_node_or_null(^"Fx") as HeroFx
		if fx:
			fx.sword_pixels(_sword.to_global(Vector3.BACK * _blade_midpoint))
		_show_sword(false)
		return
	for part: Node in _sword.get_children():
		part.queue_free()
	var length := data.blade_length
	_blade_midpoint = 0.1 + length * 0.5
	# A guarda cruza o punho. O núcleo claro termina antes da ponta ciano.
	_sword_part(Vector3(0.032, 0.036, 0.18), 0.0, snap_rift_color)
	_sword_part(Vector3(0.19, 0.04, 0.038), 0.09, snap_rift_color)
	var rim := _sword_part(Vector3(0.068, 0.018, length * 0.88), 0.1 + length * 0.44, data.edge_color)
	_sword_part(Vector3(0.038, 0.021, length * 0.86), 0.1 + length * 0.43, data.blade_color)
	var tip := PrismMesh.new()
	tip.size = Vector3(0.068, length * 0.12, 0.018)
	var point := MeshInstance3D.new()
	point.mesh = tip
	tip.material = rim.material
	point.rotation.x = PI / 2.0
	point.position.z = 0.1 + length * 0.94
	point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sword.add_child(point)
	_show_sword(true)


func _sword_part(size: Vector3, z: float, color: Color) -> BoxMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position.z = z
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sword.add_child(piece)
	return mesh


func _show_sword(active: bool) -> void:
	if _sword_tween:
		_sword_tween.kill()
	_sword_drawn = active
	if active and not _sword.visible:
		_sword.scale = Vector3.ONE * 0.001
	_sword.visible = not _paper
	_sword_tween = create_tween().set_ignore_time_scale(true)
	var size := Vector3.ONE if active else Vector3.ONE * 0.001
	_sword_tween.tween_property(_sword, ^"scale", size, 0.12)
	if not active:
		_sword_tween.tween_callback(_sword.hide)


func _on_dimension_cut(_attack: AttackData) -> void:
	var angle := _cut_sign * randf_range(0.39, 0.51)
	_cut_sign = -_cut_sign
	get_tree().call_group(RealityRift.GROUP, &"burst", _player.global_position + Vector3.UP * 1.3,
			snap_rift_color, &"dimension_cut", angle)


## Moeda dourada que o herói joga para o alto quando está parado.
func _make_token() -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.032
	mesh.bottom_radius = 0.032
	mesh.height = 0.006
	mesh.radial_segments = 20
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = token_color
	mesh.material = material
	var token := MeshInstance3D.new()
	token.name = &"Token"
	token.mesh = mesh
	token.top_level = true
	token.hide()
	add_child(token)
	return token


## No 2D a câmera vê o herói de lado: o gesto vai para o braço virado para ela.
func _camera_side_left() -> bool:
	var camera := get_viewport().get_camera_3d()
	if not camera or not Dimension.is_2d():
		return false
	return (camera.global_position - _model.global_position).dot(_model.global_basis.x) > 0.0


## Monta a árvore de animação em código (não há cena própria do modelo para guardá-la).
func _build_tree(model: Node3D) -> void:
	# Locomoção: caminhada, trote e corrida nas velocidades naturais, com os ciclos
	# sincronizados (todos fecham o passo juntos). O idle (ciclo de 6 s) fica de fora.
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = sprint_reference_speed
	loco.sync_mode = AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE
	for point: Array in [[walk_animation, walk_reference_speed], [jog_animation, jog_reference_speed],
			[sprint_animation, sprint_reference_speed]]:
		var clip := AnimationNodeAnimation.new()
		clip.animation = point[0]
		loco.add_blend_point(clip, point[1], -1, String(point[0]).get_slice("/", 1))
	var idle := AnimationNodeAnimation.new()
	idle.animation = idle_animation
	var ground := AnimationNodeTransition.new()
	ground.xfade_time = idle_blend_time
	var base := AnimationNodeTransition.new()
	base.xfade_time = blend_time + 0.05
	var air := AnimationNodeAnimation.new()
	air.animation = air_animation
	var rest := AnimationNodeAnimation.new()
	rest.animation = rest_animation
	_action_node = AnimationNodeAnimation.new()
	_action_node.animation = jump_animation
	_shot = AnimationNodeOneShot.new()
	_shot.fadein_time = action_blend
	_shot.fadeout_time = action_fade_out
	var root := AnimationNodeBlendTree.new()
	root.add_node(&"loco", loco)
	root.add_node(&"loco_scale", AnimationNodeTimeScale.new())
	root.add_node(&"idle", idle)
	root.add_node(&"ground", ground)
	root.add_node(&"air", air)
	root.add_node(&"rest", rest)
	root.add_node(&"base", base)
	root.add_node(&"action", _action_node)
	root.add_node(&"action_seek", AnimationNodeTimeSeek.new())
	root.add_node(&"action_scale", AnimationNodeTimeScale.new())
	root.add_node(&"shot", _shot)
	ground.add_input("idle")
	ground.add_input("loco")
	base.add_input("loco")
	base.add_input("air")
	base.add_input("rest")
	root.connect_node(&"loco_scale", 0, &"loco")
	root.connect_node(&"ground", 0, &"idle")
	root.connect_node(&"ground", 1, &"loco_scale")
	root.connect_node(&"base", 0, &"ground")
	root.connect_node(&"base", 1, &"air")
	root.connect_node(&"base", 2, &"rest")
	root.connect_node(&"action_seek", 0, &"action")
	root.connect_node(&"action_scale", 0, &"action_seek")
	root.connect_node(&"shot", 0, &"base")
	root.connect_node(&"shot", 1, &"action_scale")
	root.connect_node(&"output", 0, &"shot")
	_tree = AnimationTree.new()
	_tree.name = &"HeroTree"
	_tree.tree_root = root
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_player_animations)
	_tree.active = true
	_tree.set(&"parameters/base/transition_request", "loco")
	_tree.set(&"parameters/ground/transition_request", String(_ground_state))


# Solta a árvore ao sair, para não ficar recurso preso no encerramento.
func _exit_tree() -> void:
	if _tree:
		_tree.active = false
		_tree.tree_root = null
	_shot = null
	_action_node = null


func _action_playing() -> bool:
	return _tree.get(&"parameters/shot/active")


func _set_base(state: StringName) -> void:
	if state != _base_state:
		_base_state = state
		_tree.set(&"parameters/base/transition_request", String(state))


## O HeroLean só vale no 3D e fora do Modo Desenho.
func _lean_allowed() -> bool:
	return not Dimension.is_2d() and not _player.paper_mode and not _player.wall_mode


func _set_ground(state: StringName) -> void:
	if state != _ground_state:
		_ground_state = state
		_tree.set(&"parameters/ground/transition_request", String(state))


## Velocidade em que o pé da mistura anda sem patinar, numa posição da mistura. Entre dois
## pontos, o pé apoiado segue o clipe que domina: medido com escala 1, a mistura caminhada-
## trote continua com a passada da caminhada (cerca de 1,04 m/s) até perto de 2 m/s (o apoio
## da caminhada dura 60% do ciclo, o do trote 20%); trote e corrida casam pela média. Por
## isso a velocidade natural sobe com o peso do clipe de cima elevado à potência do trecho.
func _natural_speed(blend: float) -> float:
	var points: Array[float] = [walk_reference_speed, jog_reference_speed, sprint_reference_speed]
	if blend <= points[0]:
		return points[0]
	for i in range(1, points.size()):
		if blend <= points[i]:
			var weight := (blend - points[i - 1]) / maxf(points[i] - points[i - 1], 0.001)
			var power := stride_blend_power[i - 1] if i - 1 < stride_blend_power.size() else 1.0
			return lerpf(points[i - 1], points[i], pow(weight, power))
	return points[-1]


## Escala da passada: a velocidade sobre a velocidade natural da mistura. Abaixo da
## caminhada e acima da corrida o ritmo segue a velocidade; nos pontos fica em 1.
func _stride_scale(speed: float) -> float:
	return clampf(speed / _natural_speed(speed), stride_scale_min, stride_scale_max)


## Molas do VRM: troca as cadeias do paletó e do cabelo por cópias ajustadas antes de o
## modelo entrar na árvore. O VRMSecondary monta a simulação no _ready com elas, e a cada
## quadro lê gravidade, rigidez e resistência direto do recurso (só reinicia se mudarem as
## juntas, o centro, os colisores ou a lista de cadeias).
func _tune_springs(model: Node) -> void:
	for node: Node in model.find_children("*", "", true, false):
		var secondary := node as VRMSecondary
		if not secondary:
			continue
		var tuned: Array[VRMSpringBone] = []
		for spring: VRMSpringBone in secondary.spring_bones:
			tuned.append(_tuned_spring(spring))
		secondary.spring_bones = tuned


func _tuned_spring(spring: VRMSpringBone) -> VRMSpringBone:
	if not spring:
		return spring
	var joints := ",".join(spring.joint_nodes)
	var coat := not coat_joint_tag.is_empty() and joints.contains(coat_joint_tag)
	var hair := not hair_joint_tag.is_empty() and joints.contains(hair_joint_tag)
	if not coat and not hair:
		return spring
	var copy := spring.duplicate() as VRMSpringBone
	var count := copy.joint_nodes.size()
	# O valor efetivo é o da junta vezes a escala: escala 1 e o valor em todas as juntas.
	copy.gravity_power = _filled(count, coat_gravity if coat else hair_gravity)
	copy.gravity_scale = 1.0
	copy.stiffness_force = _filled(count, coat_stiffness if coat else hair_stiffness)
	copy.stiffness_scale = 1.0
	if coat:
		copy.drag_force = _filled(count, coat_drag)
		copy.drag_force_scale = 1.0
	return copy


func _filled(count: int, value: float) -> PackedFloat64Array:
	var values := PackedFloat64Array()
	values.resize(count)
	values.fill(value)
	return values


func _process(delta: float) -> void:
	_sync_flash()
	_update_paper()
	if _player.sword:
		var warning := not _player.transformed and _player.sword_left <= _player.sword.warn_time
		_sword.visible = not _paper and (not warning or fmod(_player.sword_left, 0.25) < 0.17)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var grounded := _player.is_on_floor()
	var acting := _action_playing()
	var action := String(_action_name)
	if _sword_drawn:
		var swinging := acting and action.begins_with("p/Sword")
		var tilt := Vector3.ZERO if swinging else sword_rest_tilt * (PI / 180.0)
		_sword.rotation = _sword.rotation.lerp(tilt, minf(1.0, delta * 16.0))
	# A mistura recebe a velocidade real do corpo, só com um filtro curto contra o tremor da
	# física; parado (abaixo de idle_speed) sai da mistura para o idle.
	_loco_speed = lerpf(_loco_speed, speed, 1.0 - exp(-delta / maxf(loco_filter_time, 0.001)))
	# Volta a andar com uma folga (1,5×) para não piscar no limite.
	if _loco_speed < idle_speed:
		_set_ground(&"idle")
	elif _loco_speed > idle_speed * 1.5:
		_set_ground(&"loco")
	# As animações capturadas ("m/") já vêm com as mãos certas; o giro corretivo é das outras.
	# Na locomoção, a postura parada é capturada e a caminhada não: o peso acompanha a troca.
	var twist := (1.0 if _ground_state == &"loco" else 0.0) if _base_state == &"loco" else 1.0
	if acting:
		twist = 0.0 if action.begins_with("m/") else 1.0
	_hand_twist.influence = move_toward(_hand_twist.influence, twist, delta * 8.0)
	# Mãos nos bolsos parado, andando e nos golpes capturados; livres na corrida e no ar.
	var calm := action.begins_with("m/") if acting else (_base_state == &"loco"
			and not _player.is_running() and _loco_speed < walk_max_speed)
	var pocket_target := pocket_weight if calm and grounded else 0.0
	var pocket_rate := pocket_weight / maxf(pocket_blend_time, 0.01)
	for pocket in _pockets:
		if _sword_drawn and pocket == _pockets[0]:
			pocket.influence = 0.0
			continue
		pocket.influence = move_toward(pocket.influence, pocket_target, delta * pocket_rate)
	# Peso no corpo só de pé no chão, no 3D, fora do Modo Desenho e sem golpe nem gesto. Uma
	# ação que já soltou o controle e se desfaz na locomoção (o pulo, ao pousar andando) não
	# conta como golpe: senão um pulinho pousaria sem afundo.
	var busy := _action_left > 0.0 or (acting and speed < 0.4)
	_lean.engaged = grounded and not busy and _lean_allowed() and _snap_pose.influence <= 0.0 \
			and _gesture_pose.influence <= 0.0
	_update_token(delta)
	_last_position = _player.global_position
	_was_airborne = not grounded
	if _player.is_invulnerable:
		_ghost_left -= delta
		if _ghost_left <= 0.0:
			_ghost_left = dash_ghost_interval
			_spawn_ghost()
	# Estado de base, sempre atualizado: é para ele que o golpe devolve o corpo ao terminar.
	if not grounded:
		_set_base(&"air")
	elif speed < 0.4 and rest_after > 0.0 and _idle_time >= rest_after and not _token.visible:
		_set_base(&"rest")
	else:
		_set_base(&"loco")
	_tree.set(&"parameters/loco/blend_position", minf(_loco_speed, sprint_reference_speed))
	_tree.set(&"parameters/loco_scale/scale", _stride_scale(_loco_speed))
	if _action_left > 0.0:
		_action_left = maxf(0.0, _action_left - delta)
		_action_time += delta
		if _action_startup > 0.0 and _action_time >= _action_startup:
			_action_startup = 0.0
			_tree.set(&"parameters/action_scale/scale", _action_follow_speed)
		return
	# Golpe já liberou o controle: parado, o movimento termina inteiro; andando ou no ar,
	# ele se desfaz na locomoção. O pouso acaba no tempo dele e volta ao idle.
	if acting and (speed >= 0.4 or not grounded or _action_name == land_animation):
		_tree.set(&"parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	elif acting:
		_tree.set(&"parameters/action_scale/scale", 1.0)


## Toca uma ação por cima da locomoção e segura o controle por `duration` segundos. Com
## `impact` e `startup`, a animação começa do ponto em que a preparação cabe no tempo do
## golpe (o impacto cai no frame ativo) e depois segue em velocidade quase natural.
## `start_at` começa a animação mais adiante (pula o trecho parado do início).
func _play_action(animation: StringName, duration: float, impact: float = 0.0, startup: float = 0.0,
		start_at: float = 0.0) -> void:
	if not _player_animations.has_animation(animation) or duration <= 0.0:
		return
	var length := _player_animations.get_animation(animation).length
	_action_name = animation
	_action_time = 0.0
	_action_left = duration
	var speed := 1.0
	if impact > 0.0 and startup > 0.0:
		_action_startup = startup
		_action_follow_speed = clampf((length - impact) / maxf(duration - startup, 0.05), follow_speed_min, follow_speed_max)
		speed = clampf(impact / startup, 0.8, windup_play_speed)
		start_at = maxf(0.0, impact - startup * speed)
	else:
		_action_startup = 0.0
		speed = clampf((length - start_at) / duration, 0.8, 2.0) if start_at <= 0.0 else 1.15
	_action_node.animation = animation
	_shot.fadein_time = minf(action_blend, maxf(startup, 0.04) * 0.6) if startup > 0.0 else action_blend
	_tree.set(&"parameters/action_scale/scale", speed)
	_tree.set(&"parameters/shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_tree.set(&"parameters/action_seek/seek_request", start_at)


func _on_jumped() -> void:
	# Segundo pulo, já no ar: cambalhota. O primeiro é um pulo comum.
	if _was_airborne and _player_animations.has_animation(air_flip_animation):
		_play_action(air_flip_animation, 0.6, 0.0, 0.0, air_flip_start)
	else:
		_play_action(jump_animation, 0.18)


## Pouso: amortece com os joelhos em vez de voltar direto à postura. Parado, toca o
## clipe de pouso, mais longo quanto mais forte a queda; andando ou correndo, sem clipe,
## o quadril afunda e volta numa mola (HeroLean).
func _on_landed() -> void:
	if _action_left > 0.0 or _player.landing_speed < land_min_speed:
		return
	var fall := clampf(inverse_lerp(land_soft_speed, land_hard_speed, _player.landing_speed), 0.0, 1.0)
	# No 2D e no Modo Desenho o HeroLean fica desligado: lá o pouso é sempre o clipe.
	if Vector2(_player.velocity.x, _player.velocity.z).length() >= land_still_speed and _lean_allowed():
		_lean.land(lerpf(land_dip_min, land_dip_max, fall))
		return
	if not _player_animations.has_animation(land_animation):
		return
	_play_action(land_animation, lerpf(land_duration_min, land_duration_max, fall), 0.0, 0.0, land_start)
	_tree.set(&"parameters/action_scale/scale", land_play_speed)


func _on_attack_started(attack: AttackData) -> void:
	var animation: StringName = attack_animations.get(attack.id, &"")
	if animation.is_empty():
		return
	var impact: float = attack_impacts.get(animation, HeroMoves.impact_of(String(animation).get_slice("/", 1)))
	var frames := attack.startup_frames + attack.active_frames + attack.recovery_frames
	_play_action(animation, frames / AttackRunner.FRAMES_PER_SECOND, impact,
			attack.startup_frames / AttackRunner.FRAMES_PER_SECOND)


func _on_attack_ended() -> void:
	_action_left = 0.0
	_action_startup = 0.0


func _on_hit_received(hit: HitData) -> void:
	_play_action(hit_animation, maxf(hit.hitstun, 0.2))


func _on_edit_cast(_edit: RealityEdit) -> void:
	pass  # o gesto vem de reality_snap, que cobre todas as formas de estalo


## Estalo: o braço sobe e os dedos estalam por cima do que o corpo estiver fazendo
## (andando, no ar). Não corta golpe nem reação. Ignora o hitstop do Estalo.
func _play_snap(during_attack: bool = false) -> void:
	if _action_left > 0.0 and not during_attack:
		return
	_cancel_token()
	if _snap_tween:
		_snap_tween.kill()
	_snap_pose.left = _camera_side_left()
	_snap_pose.blend = 0.0
	_snap_tween = create_tween().set_ignore_time_scale(true)
	_snap_tween.tween_property(_snap_pose, ^"influence", 1.0, snap_raise)
	_snap_tween.tween_interval(0.03)
	_snap_tween.tween_callback(_spawn_spark)
	_snap_tween.tween_property(_snap_pose, ^"blend", 1.0, snap_click)
	_snap_tween.tween_interval(snap_hold)
	_snap_tween.tween_property(_snap_pose, ^"influence", 0.0, snap_lower)


## Traços de pincel em arco em volta do corpo: abertos, afinados nas pontas, girando em
## sentidos opostos e sumindo pela cauda.
func _spawn_swirls() -> void:
	var shader := _get_swirl_shader()
	var duration := 0.3
	for i in snap_swirl_count:
		var direction := 1.0 if i % 2 == 0 else -1.0
		var arc_angle := randf_range(deg_to_rad(205.0), deg_to_rad(260.0))
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter(&"color", snap_swirl_color)
		material.set_shader_parameter(&"progress", 0.0)
		var mesh := _build_swirl_arc_mesh(arc_angle, 0.032, direction, material)
		var pivot := Node3D.new()
		var swirl := MeshInstance3D.new()
		swirl.mesh = mesh
		swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(swirl)
		_player.get_parent().add_child(pivot)
		pivot.global_position = _player.global_position + Vector3.UP * (0.65 + 0.55 * i)
		var tilt_x := (0.38 if i % 2 == 0 else -0.45) + randf_range(-0.12, 0.12)
		var tilt_z := (-0.28 if i % 2 == 0 else 0.32) + randf_range(-0.12, 0.12)
		pivot.rotation = Vector3(tilt_x, randf() * TAU, tilt_z)
		var radius := 0.58 + 0.14 * i
		swirl.scale = Vector3(radius * 0.65, 1.0, radius * 0.65)
		var spin := pivot.create_tween().set_ignore_time_scale(true).set_parallel()
		spin.tween_property(swirl, ^"scale", Vector3(radius * 1.1, 1.0, radius * 1.1), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		spin.tween_property(swirl, ^"rotation:y", direction * deg_to_rad(220.0), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		spin.tween_property(material, ^"shader_parameter/progress", 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		spin.chain().tween_callback(pivot.queue_free)


func _get_swirl_shader() -> Shader:
	if _swirl_shader == null:
		_swirl_shader = Shader.new()
		_swirl_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 color : source_color = vec4(0.62, 0.72, 1.0, 0.85);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float tail_cut = smoothstep(progress * 1.15 - 0.15, progress * 1.15 + 0.35, UV.x);
	float edge = sin(UV.y * 3.14159265);
	float tip = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float fade = 1.0 - smoothstep(0.65, 1.0, progress);
	ALBEDO = color.rgb * (0.75 + 0.45 * edge);
	ALPHA = color.a * tail_cut * tip * edge * fade;
}
"""
	return _swirl_shader


# Fita fina em arco aberto (UV.x: 0 = cauda, 1 = ponta; largura afinando nas duas pontas).
func _build_swirl_arc_mesh(arc_angle: float, half_width: float, direction: float, material: Material, segments: int = 28) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for s in segments + 1:
		var t := float(s) / float(segments)
		var angle := t * arc_angle * direction
		var taper := sin(t * PI) * pow(maxf(t, 0.001), 0.35)
		var w := half_width * taper
		var ca := cos(angle)
		var sa := sin(angle)
		mesh.surface_set_uv(Vector2(t, 0.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 + w), 0.0, -sa * (1.0 + w)))
		mesh.surface_set_uv(Vector2(t, 1.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 - w), 0.0, -sa * (1.0 - w)))
	mesh.surface_end()
	return mesh


## Clarão estrelado curto na ponta dos dedos, no instante do estalo.
func _spawn_spark() -> void:
	_spawn_swirls()
	# Ruptura na tela, a partir dos dedos: forte e na cor da dimensão na troca; ciano nos poderes.
	var shift := _snap_kind == &"shift"
	var tint := snap_rift_color
	if shift and Dimension.current_style:
		tint = Dimension.current_style.tint_flash
	get_tree().call_group(RealityRift.GROUP, &"burst",
			_fingertips[1 if _snap_pose.left else 0].global_position, tint, _snap_kind)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = snap_spark_color
	var spark := MeshInstance3D.new()
	spark.mesh = _build_spark_star_mesh(material)
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_player.get_parent().add_child(spark)
	spark.global_position = _fingertips[1 if _snap_pose.left else 0].global_position
	spark.scale = Vector3.ONE * snap_spark_size * 0.2
	var burst := spark.create_tween().set_ignore_time_scale(true).set_parallel()
	burst.tween_property(spark, ^"scale", Vector3.ONE * snap_spark_size * 1.35, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	burst.tween_property(material, ^"albedo_color:a", 0.0, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	burst.chain().tween_callback(spark.queue_free)


# Estrela de 4 pontas principais + 4 diagonais curtas no plano XY (billboard para a câmera).
func _build_spark_star_mesh(material: Material) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var rays: Array[Array] = [
		[Vector3.RIGHT, 1.0, 0.11],
		[Vector3.UP, 1.0, 0.11],
		[Vector3(0.7071, 0.7071, 0.0), 0.48, 0.06],
		[Vector3(-0.7071, 0.7071, 0.0), 0.48, 0.06],
	]
	var center_color := Color(1.0, 1.0, 1.0, 1.0)
	var mid_color := Color(1.0, 1.0, 1.0, 0.35)
	var tip_color := Color(1.0, 1.0, 1.0, 0.0)
	for ray: Array in rays:
		var dir: Vector3 = ray[0]
		var length: float = ray[1]
		var half_w: float = ray[2]
		var perp := Vector3(-dir.y, dir.x, 0.0) * half_w
		var tip_a := dir * length
		var tip_b := -dir * length
		for tip: Vector3 in [tip_a, tip_b]:
			mesh.surface_set_color(center_color)
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(mid_color)
			mesh.surface_add_vertex(perp)
			mesh.surface_set_color(tip_color)
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(center_color)
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(tip_color)
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(mid_color)
			mesh.surface_add_vertex(-perp)
	mesh.surface_end()
	return mesh


## Parado e livre, o herói joga a ficha para o alto e apanha. Qualquer ação cancela.
func _update_token(delta: float) -> void:
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	# No modo Desenho ele é uma pintura chapada: a moeda 3D sairia do plano do desenho.
	var idle := _action_left <= 0.0 and _player.is_on_floor() and speed < 0.4 and not _paper \
			and not _player.is_invulnerable and _snap_pose.influence <= 0.0 and _gesture_pose.influence <= 0.0
	if not idle:
		_idle_time = 0.0
		_cancel_token()
		return
	_idle_time += delta
	if _idle_time >= _token_wait and (rest_after <= 0.0 or _idle_time < rest_after) and not _token.visible:
		_token_wait = _idle_time + randf_range(token_wait_min, token_wait_max)
		_play_token()
	if _token.visible:
		var arc := 4.0 * token_height * _token_air * (1.0 - _token_air)
		_token.global_position = _palms[1 if _token_pose.left else 0].global_position + Vector3.UP * arc
		_token.global_basis = _model.global_basis.orthonormalized() * Basis(Vector3.RIGHT, _token_air * TAU * 5.0)


func _play_token() -> void:
	_token_pose.left = _camera_side_left()
	_token_pose.blend = 0.0
	_token_air = 0.0
	_token.show()
	_token_tween = create_tween()
	_token_tween.tween_property(_token_pose, ^"influence", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	for toss in 2:
		_token_tween.tween_interval(0.15)
		_token_tween.tween_property(self, ^"_token_air", 0.0, 0.0)
		_token_tween.tween_property(_token_pose, ^"blend", 1.0, 0.06)
		_token_tween.parallel().tween_property(self, ^"_token_air", 1.0, token_flight)
		_token_tween.parallel().tween_property(_token_pose, ^"blend", 0.0, 0.12).set_delay(0.12)
	_token_tween.tween_interval(0.2)
	_token_tween.tween_property(_token_pose, ^"influence", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	_token_tween.tween_callback(_end_token)


func _end_token() -> void:
	_token.hide()
	_token_wait = randf_range(token_wait_min, token_wait_max)


func _cancel_token() -> void:
	if not _token.visible:
		return
	_token_tween.kill()
	_end_token()
	_token_tween = create_tween()
	_token_tween.tween_property(_token_pose, ^"influence", 0.0, 0.1)


## Desvio automático: ele não sai do lugar. O corpo sai da linha do golpe para o lado
## oposto ao do atacante; uma esquiva em andamento não é reiniciada por outro golpe (num
## bando eles chegam em rajada e reiniciar a cada um deixava o movimento robótico).
func _on_prescience_dodged(perfect: bool) -> void:
	_cancel_token()
	var now := Time.get_ticks_msec()
	if perfect or now - _last_dodge_ghost_msec > 250:
		_last_dodge_ghost_msec = now
		var here := _model.global_transform
		_model.global_position -= _player.global_position - _last_position
		_spawn_ghost()
		_model.global_transform = here
	if perfect:
		return
	if (_dodge_tween and _dodge_tween.is_running()) or (_action_left > 0.0 and dodge_animations.has(_action_name)):
		return
	_dodge_count += 1
	# De onde vem o golpe, em relação para onde o herói olha.
	var forward := _player.facing_direction
	forward.y = 0.0
	forward = forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
	var right := forward.cross(Vector3.UP)
	var ahead := 1.0
	var side := 0.0
	if is_instance_valid(_last_attacker):
		var to_attacker := _last_attacker.global_position - _player.global_position
		to_attacker.y = 0.0
		if not to_attacker.is_zero_approx():
			to_attacker = to_attacker.normalized()
			ahead = to_attacker.dot(forward)
			side = to_attacker.dot(right)
	if dodge_dash_every > 0 and _dodge_count % dodge_dash_every == 0:
		_model.position = Vector3.ZERO
		_model.show()
		_dodge_tween = create_tween().set_ignore_time_scale(true)
		# Dash de ida e volta para o lado contrário ao do atacante.
		var away_side := -signf(side) if absf(side) > 0.2 else (1.0 if _dodge_count % 2 == 0 else -1.0)
		var world_offset := right * away_side * dodge_dash_distance
		if Dimension.is_2d() and is_instance_valid(_last_attacker):
			# No plano não há lado: recua no eixo, para longe do atacante.
			var along := signf((_last_attacker.global_position - _player.global_position).dot(Dimension.plane_axis))
			world_offset = Dimension.plane_axis * -(along if along != 0.0 else 1.0) * dodge_dash_distance * 0.7
		var parent := _model.get_parent_node_3d()
		var offset := parent.global_basis.inverse() * world_offset if parent else world_offset
		_dodge_tween.tween_property(_model, ^"position", offset, dodge_dash_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_dodge_tween.tween_callback(_spawn_ghost)
		_dodge_tween.tween_interval(dodge_dash_away)
		_dodge_tween.tween_property(_model, ^"position", Vector3.ZERO, dodge_dash_time * 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		return
	if _action_left > 0.0:
		return
	if matador_every > 0 and _dodge_count % matador_every == 0 and is_instance_valid(_last_attacker) and ahead > 0.3:
		_matador(_last_attacker)
		return
	if deflect_every > 0 and _dodge_count % deflect_every == 0 and ahead > 0.0:
		_play_gesture(DEFLECT_A, DEFLECT_B, 0.06, 0.08, 0.14, 0.25)
		return
	# Atacante atrás: avança para fora; à esquerda: sai para a direita; à frente ou à
	# direita: recua (à frente alterna com o passo lateral).
	var pick: StringName = &"m/dodge_retreat"
	if ahead < -0.3:
		pick = &"m/dodge_advance"
	elif side < -0.3 or (side <= 0.3 and _dodge_count % 2 == 0):
		pick = &"m/dodge_right"
	if not dodge_animations.has(pick):
		pick = dodge_animations.keys()[0]
	_play_action(pick, dodge_duration, 0.0, 0.0, dodge_animations[pick])


## Toureiro: o atacante passa direto e vai parar do outro lado, de costas; o herói só
## acompanha com o braço.
func _matador(attacker: Node3D) -> void:
	var through := _player.global_position - attacker.global_position
	through.y = 0.0
	if Dimension.is_2d():
		through = Dimension.plane_axis * signf(through.dot(Dimension.plane_axis))
	if through.is_zero_approx():
		return
	var where := _player.global_position + through.normalized() * matador_distance
	where.y = attacker.global_position.y
	attacker.global_position = where
	attacker.reset_physics_interpolation()
	_play_gesture(DEFLECT_A, DEFLECT_B, 0.06, 0.12, 0.2, 0.3)


## Gesto de um braço por cima do que o corpo estiver fazendo: sobe (A), muda para B uma ou
## mais vezes e desce. Usa o braço virado para a câmera no 2D.
func _play_gesture(a: Dictionary[StringName, Vector3], b: Dictionary[StringName, Vector3], raise: float,
		change: float, hold: float, lower: float, repeats: int = 1) -> void:
	_cancel_token()
	if _gesture_tween:
		_gesture_tween.kill()
	_gesture_pose.pose_a = a
	_gesture_pose.pose_b = b
	_gesture_pose.left = _camera_side_left()
	_gesture_pose.blend = 0.0
	_gesture_tween = create_tween().set_ignore_time_scale(true)
	_gesture_tween.tween_property(_gesture_pose, ^"influence", 1.0, raise).set_trans(Tween.TRANS_SINE)
	for i in repeats:
		_gesture_tween.tween_property(_gesture_pose, ^"blend", 1.0, change).set_trans(Tween.TRANS_SINE)
		_gesture_tween.tween_interval(hold)
		if i < repeats - 1:
			_gesture_tween.tween_property(_gesture_pose, ^"blend", 0.0, change).set_trans(Tween.TRANS_SINE)
	_gesture_tween.tween_property(_gesture_pose, ^"influence", 0.0, lower).set_trans(Tween.TRANS_SINE)


## Fim de um combo longo: ajeita o colarinho, sem pressa.
func _on_combo_changed(count: int) -> void:
	if count == 0 and _last_combo >= collar_after_combo and _action_left <= 0.0:
		_play_gesture(COLLAR_A, COLLAR_B, 0.3, 0.12, 0.25, 0.4, 2)
	_last_combo = count


## Transformação: estala os dedos e o cabelo fica branco (sem aura).
func set_transformed(active: bool) -> void:
	if active == transformed:
		return
	transformed = active
	if not _hair:
		_hair = _model.find_child("Hair", true, false) as MeshInstance3D
	if active and _hair and not _white_hair:
		_white_hair = _make_white_hair()
	_transform_serial += 1
	var serial := _transform_serial
	# Estalo com a coluna de luz da Transformação (RealityRift): o cabelo muda no clique dos dedos.
	_snap_kind = &"transform" if active else &"revert"
	_play_snap()
	await get_tree().create_timer(snap_raise + 0.03 + snap_click, true, false, true).timeout
	if serial != _transform_serial:
		return
	if _hair:
		_hair.set_surface_override_material(0, _white_hair if transformed else null)
	_player.set_transformed(transformed)
	_player.reality_snap.emit(&"transform" if transformed else &"revert")


# Copia o material do cabelo com a textura clareada: branco com as mechas ainda visíveis.
func _make_white_hair() -> ShaderMaterial:
	var original := _hair.mesh.surface_get_material(0) as ShaderMaterial
	var material := original.duplicate() as ShaderMaterial
	var texture := original.get_shader_parameter(&"_MainTex") as Texture2D
	if texture and DisplayServer.get_name() != "headless":
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.resize(512, 512, Image.INTERPOLATE_BILINEAR)
		image.convert(Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				var light := clampf(0.74 + pixel.get_luminance() * 1.7, 0.0, 1.0)
				image.set_pixel(x, y, Color(light * 0.96, light * 0.98, light, pixel.a))
		var white := ImageTexture.create_from_image(image)
		material.set_shader_parameter(&"_MainTex", white)
		material.set_shader_parameter(&"_ShadeTexture", white)
	material.set_shader_parameter(&"_ShadeColor", Color(0.78, 0.84, 0.95))
	return material


## Teclas do herói: provocação e transformação.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == transform_key:
		set_transformed(not transformed)
		get_viewport().set_input_as_handled()
		return
	if key and key.pressed and not key.echo and key.physical_keycode == taunt_key and _action_left <= 0.0:
		_play_gesture(BECKON_A, BECKON_B, 0.25, 0.16, 0.12, 0.35, 3)
		get_viewport().set_input_as_handled()


func _on_dashed() -> void:
	_ghost_left = dash_ghost_interval
	_spawn_ghost()
	if dash_hides_model:
		_model.hide()


func _on_dash_ended() -> void:
	_model.show()
	_spawn_ghost()


## Imagem do herói congelada na pose atual, numa cor só, que se apaga.
func _spawn_ghost() -> void:
	var ghost := _model.duplicate(0) as Node3D
	for extra: Node in ghost.find_children("*", "AnimationMixer", true, false) + ghost.find_children("*", "SkeletonModifier3D", true, false):
		extra.free()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = dash_ghost_color
	for mesh: Node in ghost.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).material_override = material
		(mesh as GeometryInstance3D).material_overlay = null
	_player.get_parent().add_child(ghost)
	ghost.global_transform = _model.global_transform
	ghost.show()
	var fade := ghost.create_tween()
	fade.tween_property(material, ^"albedo_color:a", 0.0, dash_ghost_duration)
	fade.tween_callback(ghost.queue_free)


func _sync_flash() -> void:
	var wanted: Material = flash_source.material_override if flash_source else null
	if wanted == _flash:
		return
	_flash = wanted
	for mesh in _meshes:
		# O piscar de dano tem prioridade; sem ele, volta o traço de desenho se estiver ligado.
		mesh.material_overlay = _flash if _flash else (_paper_material if _paper else null)
