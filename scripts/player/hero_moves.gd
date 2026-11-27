class_name HeroMoves
extends RefCounted
## Golpes e posturas do herói feitos à mão, como poses-chave, e convertidos em animações
## para o esqueleto humanoide. Cada pose diz só o que muda em relação à BASE.
## Ângulos em graus (ordem YXZ), nos eixos globais da pose de repouso (T-pose: frente +Z,
## cima +Y, braço direito em -X), relativos ao osso pai:
##   perna para a frente = X negativo; joelho dobrado = X positivo na canela;
##   tronco para a frente = X positivo; girar para a esquerda = Y positivo;
##   braço direito para baixo = Z positivo (o esquerdo é o contrário).
## Chaves especiais: "HipsPos" (deslocamento do quadril em metros) e "Fingers" (dedos).

const SKELETON_PATH := "GeneralSkeleton"
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const FINGER_PARTS: Array[String] = ["Proximal", "Intermediate", "Distal"]

## Postura: ereto, mãos na altura dos bolsos, pés próximos.
const BASE: Dictionary = {
	"Hips": Vector3(0, 0, 0), "HipsPos": Vector3(0, 0, 0),
	"Spine": Vector3(2, 0, 0), "Chest": Vector3(2, 0, 0), "UpperChest": Vector3(0, 0, 0),
	"Neck": Vector3(0, 0, 0), "Head": Vector3(0, 0, 0),
	"RightUpperArm": Vector3(14, 0, 74), "RightLowerArm": Vector3(0, 48, 0), "RightHand": Vector3(0, 0, 0),
	"LeftUpperArm": Vector3(14, 0, -74), "LeftLowerArm": Vector3(0, -48, 0), "LeftHand": Vector3(0, 0, 0),
	"RightUpperLeg": Vector3(0, 0, -4), "RightLowerLeg": Vector3(0, 0, 0), "RightFoot": Vector3(0, 0, 0),
	"LeftUpperLeg": Vector3(0, 0, 4), "LeftLowerLeg": Vector3(0, 0, 0), "LeftFoot": Vector3(0, 0, 0),
	"Fingers": 55.0,
}
## Ele luta só com as pernas, mas o corpo acompanha: os ombros giram contra o quadril, um
## braço vai para trás e o outro sobe, e o peso passa para a perna de apoio.
## GUARD serve aos chutes com a perna direita; GUARD_L, aos da esquerda.
const GUARD: Dictionary = {
	"RightUpperArm": Vector3(34, 0, 66), "RightLowerArm": Vector3(0, 30, 0),
	"LeftUpperArm": Vector3(-24, 0, -62), "LeftLowerArm": Vector3(0, -70, 0),
	"UpperChest": Vector3(0, -16, 0), "Neck": Vector3(0, 8, 0),
	"HipsPos": Vector3(0.06, -0.02, 0),
}
const GUARD_L: Dictionary = {
	"LeftUpperArm": Vector3(34, 0, -66), "LeftLowerArm": Vector3(0, -30, 0),
	"RightUpperArm": Vector3(-24, 0, 62), "RightLowerArm": Vector3(0, 70, 0),
	"UpperChest": Vector3(0, 16, 0), "Neck": Vector3(0, -8, 0),
	"HipsPos": Vector3(-0.06, -0.02, 0),
}
## Antecipação: o corpo afunda um pouco antes de soltar o golpe.
const DIP: Dictionary = {
	"HipsPos": Vector3(0, -0.05, 0), "Spine": Vector3(6, 0, 0),
	"RightUpperLeg": Vector3(-12, 0, -4), "RightLowerLeg": Vector3(22, 0, 0),
	"LeftUpperLeg": Vector3(-12, 0, 4), "LeftLowerLeg": Vector3(22, 0, 0),
}
const CHAMBER: Dictionary = {
	"RightUpperLeg": Vector3(-95, 0, -4), "RightLowerLeg": Vector3(115, 0, 0),
	"LeftUpperLeg": Vector3(-8, 0, 4), "LeftLowerLeg": Vector3(14, 0, 0), "Spine": Vector3(-5, 0, 0),
}
const TUCK: Dictionary = {
	"RightUpperLeg": Vector3(-105, 0, -4), "RightLowerLeg": Vector3(125, 0, 0),
	"LeftUpperLeg": Vector3(-105, 0, 4), "LeftLowerLeg": Vector3(125, 0, 0),
	"Spine": Vector3(18, 0, 0), "Chest": Vector3(12, 0, 0),
}
const CROUCH: Dictionary = {
	"HipsPos": Vector3(0, -0.16, 0), "Hips": Vector3(8, 0, 0),
	"RightUpperLeg": Vector3(-50, 0, -6), "RightLowerLeg": Vector3(75, 0, 0), "RightFoot": Vector3(-25, 0, 0),
	"LeftUpperLeg": Vector3(-50, 0, 6), "LeftLowerLeg": Vector3(75, 0, 0), "LeftFoot": Vector3(-25, 0, 0),
}

## nome -> {length, loop, impact (s, para golpes), keys: [[tempo, [poses somadas à BASE]], ...]}
const MOVES: Dictionary = {
	"Stand": {"length": 3.2, "loop": true, "keys": [
		[0.0, []],
		[1.6, [{"Spine": Vector3(4, 0, 0), "Chest": Vector3(4, 0, 0), "Head": Vector3(-3, 0, 0),
			"RightUpperArm": Vector3(14, 0, 76), "LeftUpperArm": Vector3(14, 0, -76)}]],
		[3.2, []],
	]},
	## Chute baixo e rápido com a perna esquerda.
	"LowKick": {"length": 0.5, "impact": 0.18, "keys": [
		[0.0, []],
		[0.09, [GUARD_L, {"LeftUpperLeg": Vector3(-55, 0, 4), "LeftLowerLeg": Vector3(75, 0, 0),
			"RightUpperLeg": Vector3(-5, 0, -4), "RightLowerLeg": Vector3(10, 0, 0)}]],
		[0.18, [GUARD_L, {"LeftUpperLeg": Vector3(-62, 0, 4), "LeftLowerLeg": Vector3(4, 0, 0),
			"LeftFoot": Vector3(-20, 0, 0), "Spine": Vector3(-8, 0, 0),
			"RightUpperLeg": Vector3(-4, 0, -4), "RightLowerLeg": Vector3(8, 0, 0)}]],
		[0.3, [GUARD_L, {"LeftUpperLeg": Vector3(-50, 0, 4), "LeftLowerLeg": Vector3(70, 0, 0)}]],
		[0.5, []],
	]},
	## No ar: joelhada.
	"FlyingKnee": {"length": 0.55, "impact": 0.16, "keys": [
		[0.0, [{"RightUpperLeg": Vector3(-30, 0, -4), "RightLowerLeg": Vector3(60, 0, 0)}]],
		[0.16, [GUARD, {"RightUpperLeg": Vector3(-105, 0, -4), "RightLowerLeg": Vector3(125, 0, 0),
			"LeftUpperLeg": Vector3(15, 0, 4), "LeftLowerLeg": Vector3(35, 0, 0), "Spine": Vector3(-6, 0, 0)}]],
		[0.36, [GUARD, {"RightUpperLeg": Vector3(-95, 0, -4), "RightLowerLeg": Vector3(120, 0, 0),
			"LeftUpperLeg": Vector3(12, 0, 4), "LeftLowerLeg": Vector3(30, 0, 0)}]],
		[0.55, [{"RightUpperLeg": Vector3(-20, 0, -4), "RightLowerLeg": Vector3(30, 0, 0)}]],
	]},
	## No ar: chute em mergulho, uma perna esticada e a outra recolhida.
	"DiveKick": {"length": 0.75, "impact": 0.3, "keys": [
		[0.0, [TUCK]],
		[0.3, [GUARD, {"Hips": Vector3(-28, 0, 0), "RightUpperLeg": Vector3(-62, 0, -4),
			"RightLowerLeg": Vector3(0, 0, 0), "RightFoot": Vector3(-20, 0, 0),
			"LeftUpperLeg": Vector3(-95, 0, 4), "LeftLowerLeg": Vector3(125, 0, 0), "Spine": Vector3(10, 0, 0)}]],
		[0.55, [GUARD, {"Hips": Vector3(-24, 0, 0), "RightUpperLeg": Vector3(-58, 0, -4),
			"RightLowerLeg": Vector3(4, 0, 0), "LeftUpperLeg": Vector3(-90, 0, 4), "LeftLowerLeg": Vector3(120, 0, 0)}]],
		[0.75, [{"RightUpperLeg": Vector3(-20, 0, -4), "RightLowerLeg": Vector3(30, 0, 0),
			"LeftUpperLeg": Vector3(-20, 0, 4), "LeftLowerLeg": Vector3(30, 0, 0)}]],
	]},
	## Esquivas sem sair do lugar: o quadril desliza, um joelho dobra, o tronco some da linha
	## do golpe e a cabeça fica de pé. Entram rápido, assentam e voltam devagar.
	"DodgeRight": {"length": 0.62, "keys": [
		[0.0, []],
		[0.1, [{"HipsPos": Vector3(-0.13, -0.07, 0), "Spine": Vector3(0, 6, 17), "Chest": Vector3(0, 4, 13),
			"UpperChest": Vector3(0, 0, 8), "Neck": Vector3(0, -6, -13), "Head": Vector3(0, -8, -13),
			"RightUpperLeg": Vector3(-20, 0, -12), "RightLowerLeg": Vector3(38, 0, 0),
			"LeftUpperLeg": Vector3(0, 0, 14), "LeftLowerLeg": Vector3(4, 0, 0),
			"LeftUpperArm": Vector3(10, 0, -60), "RightUpperArm": Vector3(18, 0, 78)}]],
		[0.28, [{"HipsPos": Vector3(-0.1, -0.05, 0), "Spine": Vector3(0, 4, 13), "Chest": Vector3(0, 3, 10),
			"UpperChest": Vector3(0, 0, 6), "Neck": Vector3(0, -4, -10), "Head": Vector3(0, -6, -10),
			"RightUpperLeg": Vector3(-15, 0, -10), "RightLowerLeg": Vector3(28, 0, 0),
			"LeftUpperLeg": Vector3(0, 0, 11), "LeftUpperArm": Vector3(12, 0, -66)}]],
		[0.62, []],
	]},
	"DodgeLeft": {"length": 0.62, "keys": [
		[0.0, []],
		[0.1, [{"HipsPos": Vector3(0.13, -0.07, 0), "Spine": Vector3(0, -6, -17), "Chest": Vector3(0, -4, -13),
			"UpperChest": Vector3(0, 0, -8), "Neck": Vector3(0, 6, 13), "Head": Vector3(0, 8, 13),
			"LeftUpperLeg": Vector3(-20, 0, 12), "LeftLowerLeg": Vector3(38, 0, 0),
			"RightUpperLeg": Vector3(0, 0, -14), "RightLowerLeg": Vector3(4, 0, 0),
			"RightUpperArm": Vector3(10, 0, 60), "LeftUpperArm": Vector3(18, 0, -78)}]],
		[0.28, [{"HipsPos": Vector3(0.1, -0.05, 0), "Spine": Vector3(0, -4, -13), "Chest": Vector3(0, -3, -10),
			"UpperChest": Vector3(0, 0, -6), "Neck": Vector3(0, 4, 10), "Head": Vector3(0, 6, 10),
			"LeftUpperLeg": Vector3(-15, 0, 10), "LeftLowerLeg": Vector3(28, 0, 0),
			"RightUpperLeg": Vector3(0, 0, -11), "RightUpperArm": Vector3(12, 0, 66)}]],
		[0.62, []],
	]},
	"DodgeBack": {"length": 0.66, "keys": [
		[0.0, []],
		[0.11, [{"HipsPos": Vector3(0, -0.06, -0.12), "Spine": Vector3(-20, 0, 0), "Chest": Vector3(-14, 0, 0),
			"UpperChest": Vector3(-6, 0, 0), "Neck": Vector3(12, 0, 0), "Head": Vector3(14, 0, 0),
			"LeftUpperLeg": Vector3(16, 0, 4), "LeftLowerLeg": Vector3(26, 0, 0),
			"RightUpperLeg": Vector3(-14, 0, -4), "RightLowerLeg": Vector3(8, 0, 0),
			"RightUpperArm": Vector3(-8, 0, 70), "LeftUpperArm": Vector3(-8, 0, -70)}]],
		[0.3, [{"HipsPos": Vector3(0, -0.04, -0.09), "Spine": Vector3(-15, 0, 0), "Chest": Vector3(-10, 0, 0),
			"Neck": Vector3(9, 0, 0), "Head": Vector3(10, 0, 0),
			"LeftUpperLeg": Vector3(12, 0, 4), "LeftLowerLeg": Vector3(20, 0, 0), "RightUpperLeg": Vector3(-10, 0, -4)}]],
		[0.66, []],
	]},
	"FrontKick": {"length": 0.62, "impact": 0.24, "keys": [
		[0.0, []],
		[0.06, [DIP]],
		[0.13, [GUARD, CHAMBER]],
		[0.24, [GUARD, {"RightUpperLeg": Vector3(-100, 0, -4), "RightLowerLeg": Vector3(4, 0, 0),
			"RightFoot": Vector3(-25, 0, 0), "Spine": Vector3(-12, 0, 0), "Chest": Vector3(-6, 0, 0),
			"LeftUpperLeg": Vector3(-4, 0, 4), "LeftLowerLeg": Vector3(8, 0, 0)}]],
		[0.38, [GUARD, CHAMBER]],
		[0.62, []],
	]},
	"SideKick": {"length": 0.74, "impact": 0.3, "keys": [
		[0.0, []],
		[0.07, [DIP]],
		[0.16, [GUARD, {"Hips": Vector3(0, 55, 0), "RightUpperLeg": Vector3(-70, 0, -35),
			"RightLowerLeg": Vector3(115, 0, 0), "Neck": Vector3(0, -25, 0), "Head": Vector3(0, -25, 0)}]],
		[0.3, [GUARD, {"Hips": Vector3(0, 85, 0), "RightUpperLeg": Vector3(0, 0, -98),
			"RightLowerLeg": Vector3(0, 0, 0), "Spine": Vector3(0, 0, -20), "Chest": Vector3(0, 0, -14),
			"Neck": Vector3(0, -40, 12), "Head": Vector3(0, -40, 10),
			"LeftUpperLeg": Vector3(0, 0, 6), "LeftLowerLeg": Vector3(6, 0, 0)}]],
		[0.46, [GUARD, {"Hips": Vector3(0, 55, 0), "RightUpperLeg": Vector3(-70, 0, -35),
			"RightLowerLeg": Vector3(115, 0, 0), "Neck": Vector3(0, -25, 0), "Head": Vector3(0, -25, 0)}]],
		[0.74, []],
	]},
	"AxeKick": {"length": 0.95, "impact": 0.5, "keys": [
		[0.0, []],
		[0.09, [DIP]],
		[0.2, [GUARD, {"RightUpperLeg": Vector3(-65, 0, -14), "RightLowerLeg": Vector3(25, 0, 0),
			"Spine": Vector3(-6, 0, 0)}]],
		[0.38, [GUARD, {"RightUpperLeg": Vector3(-152, 0, -10), "RightLowerLeg": Vector3(0, 0, 0),
			"RightFoot": Vector3(20, 0, 0), "Spine": Vector3(-16, 0, 0), "Chest": Vector3(-8, 0, 0),
			"HipsPos": Vector3(0, 0.03, 0)}]],
		[0.5, [GUARD, {"RightUpperLeg": Vector3(-70, 0, -4), "RightLowerLeg": Vector3(4, 0, 0),
			"Spine": Vector3(16, 0, 0), "Chest": Vector3(10, 0, 0),
			"LeftUpperLeg": Vector3(-12, 0, 4), "LeftLowerLeg": Vector3(20, 0, 0), "HipsPos": Vector3(0, -0.04, 0)}]],
		[0.66, [{"RightUpperLeg": Vector3(-14, 0, -4), "RightLowerLeg": Vector3(10, 0, 0), "Spine": Vector3(8, 0, 0)}]],
		[0.95, []],
	]},
	## Chute para cima com cambalhota para trás.
	"FlipKick": {"length": 0.9, "impact": 0.3, "keys": [
		[0.0, []],
		[0.12, [GUARD, CROUCH]],
		[0.3, [GUARD, {"Hips": Vector3(-75, 0, 0), "HipsPos": Vector3(0, 0.35, 0),
			"RightUpperLeg": Vector3(-65, 0, -4), "RightLowerLeg": Vector3(0, 0, 0),
			"LeftUpperLeg": Vector3(-20, 0, 4), "LeftLowerLeg": Vector3(70, 0, 0)}]],
		[0.44, [GUARD, TUCK, {"Hips": Vector3(-170, 0, 0), "HipsPos": Vector3(0, 0.6, 0)}]],
		[0.58, [GUARD, TUCK, {"Hips": Vector3(-265, 0, 0), "HipsPos": Vector3(0, 0.4, 0)}]],
		[0.72, [CROUCH, {"Hips": Vector3(-352, 0, 0)}]],
		[0.9, []],
	]},
	## Cambalhota para a frente no pulo.
	"FrontFlip": {"length": 0.62, "keys": [
		[0.0, [CROUCH]],
		[0.14, [TUCK, {"Hips": Vector3(80, 0, 0)}]],
		[0.3, [TUCK, {"Hips": Vector3(180, 0, 0)}]],
		[0.46, [TUCK, {"Hips": Vector3(280, 0, 0)}]],
		[0.62, [{"Hips": Vector3(360, 0, 0), "RightUpperLeg": Vector3(-20, 0, -4), "RightLowerLeg": Vector3(25, 0, 0),
			"LeftUpperLeg": Vector3(-20, 0, 4), "LeftLowerLeg": Vector3(25, 0, 0)}]],
	]},
}


## Monta a biblioteca. `hand_twist` é o giro (graus) que o HeroBoneOffset soma às mãos em
## todas as animações; aqui ele é descontado, porque estas poses já nascem certas.
static func build(skeleton: Skeleton3D, hand_twist: float) -> AnimationLibrary:
	var library := AnimationLibrary.new()
	for move_name: String in MOVES:
		library.add_animation(move_name, _build_move(skeleton, MOVES[move_name], hand_twist))
	return library


static func impact_of(move_name: StringName) -> float:
	var move: Dictionary = MOVES.get(String(move_name), {})
	return move.get("impact", 0.0)


static func _build_move(skeleton: Skeleton3D, move: Dictionary, hand_twist: float) -> Animation:
	var animation := Animation.new()
	animation.length = move["length"]
	animation.loop_mode = Animation.LOOP_LINEAR if move.get("loop", false) else Animation.LOOP_NONE
	var tracks: Dictionary[String, int] = {}
	var last: Dictionary[String, Quaternion] = {}
	var hips := skeleton.find_bone("Hips")
	var position_track := animation.add_track(Animation.TYPE_POSITION_3D)
	animation.track_set_path(position_track, "%s:Hips" % SKELETON_PATH)
	animation.track_set_interpolation_type(position_track, Animation.INTERPOLATION_CUBIC)
	for key: Array in move["keys"]:
		var time: float = key[0]
		var pose := BASE.duplicate()
		for layer: Dictionary in key[1]:
			pose.merge(layer, true)
		animation.position_track_insert_key(position_track, time, skeleton.get_bone_rest(hips).origin + (pose["HipsPos"] as Vector3))
		var turns: Dictionary[String, Quaternion] = {}
		for bone_name: String in pose:
			if pose[bone_name] is Vector3 and bone_name != "HipsPos":
				turns[bone_name] = _euler(pose[bone_name])
		var curl: float = pose["Fingers"]
		for side: String in ["Right", "Left"]:
			var sign := 1.0 if side == "Right" else -1.0
			for extra: String in ["LowerArm", "Hand"]:
				turns[side + extra] = turns[side + extra] * Quaternion(Vector3.RIGHT, deg_to_rad(-hand_twist * 0.5))
			for finger: String in FINGERS:
				for part: String in FINGER_PARTS:
					turns[side + finger + part] = Quaternion(Vector3.BACK, deg_to_rad(curl * sign))
			turns[side + "ThumbMetacarpal"] = _euler(Vector3(curl * 0.5, -curl * 0.3 * sign, 0))
		for bone_name: String in turns:
			var bone := skeleton.find_bone(bone_name)
			if bone < 0:
				continue
			if not tracks.has(bone_name):
				tracks[bone_name] = animation.add_track(Animation.TYPE_ROTATION_3D)
				animation.track_set_path(tracks[bone_name], "%s:%s" % [SKELETON_PATH, bone_name])
				animation.track_set_interpolation_type(tracks[bone_name], Animation.INTERPOLATION_CUBIC)
			var rest_global := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
			var rest_local := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			var local := (rest_local * rest_global.inverse() * turns[bone_name] * rest_global).normalized()
			if last.has(bone_name) and last[bone_name].dot(local) < 0.0:
				local = -local  # mesmo giro, sinal que mantém a interpolação pelo caminho curto
			last[bone_name] = local
			animation.rotation_track_insert_key(tracks[bone_name], time, local)
	return animation


static func _euler(degrees: Vector3) -> Quaternion:
	return Quaternion.from_euler(degrees * (PI / 180.0))
