extends SceneTree

# Gera os vilões humanos (tarefa 015):
#   scenes/enemies/looks/{vaia,paparazzo,montadora}_look.tscn
#   data/materials/enemies/*.tres (adereços)
# Cada cena é uma raiz VillainLookModel com o corpo humano (VRM do protagonista)
# instanciado dentro, a lista de estilos que o repinta e os adereços presos aos
# ossos por BoneAttachment3D externo. Nada é copiado do VRM: trocar o corpo é
# trocar BODY_SCENE (precisa do esqueleto humanoide padrão do Godot).
# Uso: godot_console --headless --path . -s tools/build_enemy_villains.gd

const BODY_SCENE: String = "res://assets/models/protagonista/protagonista.vrm"
const LIBRARIES: Dictionary[StringName, String] = {
	&"p": "res://assets/models/protagonista/protagonista_anims.res",
	&"m": "res://assets/models/protagonista/hero_mixamo.res",
}
const LOOKS_DIR: String = "res://scenes/enemies/looks"
const MATERIALS_DIR: String = "res://data/materials/enemies"
## Instante (s) do impacto de cada animação de golpe, medido no esqueleto.
const IMPACTS: Dictionary[StringName, float] = {
	&"p/Punch_Jab": 0.2, &"p/Punch_Cross": 0.3, &"p/Melee_Hook": 0.27,
	&"p/Sword_Regular_A": 0.23, &"p/Sword_Regular_B": 0.25, &"p/Sword_Attack": 0.43,
	&"p/OverhandThrow": 0.38, &"m/low_kick": 0.6, &"m/side_kick": 0.63, &"m/front_kick": 1.13,
}

var _toon: Shader = load("res://shaders/toon.gdshader")
var _outline: Material = load("res://data/materials/outline.tres")
var _model_script: Script = load("res://scripts/enemies/villain_look_model.gd")
var _style_script: Script = load("res://scripts/enemies/character_surface_style.gd")
var _failed: bool = false


func _initialize() -> void:
	for dir: String in [LOOKS_DIR, MATERIALS_DIR]:
		DirAccess.make_dir_recursive_absolute(dir)
	for file: String in DirAccess.get_files_at(MATERIALS_DIR):
		if file.ends_with(".tres"):
			DirAccess.remove_absolute(MATERIALS_DIR.path_join(file))
	_save(_build_vaia(), "vaia_look")
	_save(_build_paparazzo(), "paparazzo_look")
	_save(_build_montadora(), "montadora_look")
	_save(_build_puxador(), "puxador_look")
	quit(1 if _failed else 0)


# --- utilitários ------------------------------------------------------------------

func _material(file: String, color: Color, outlined: bool = true, unlit: bool = false) -> ShaderMaterial:
	var path := "%s/%s.tres" % [MATERIALS_DIR, file]
	var material := ShaderMaterial.new()
	material.shader = _toon
	material.set_shader_parameter(&"albedo", color)
	if unlit:
		material.set_shader_parameter(&"unlit", true)
	if outlined:
		material.next_pass = _outline
	if ResourceSaver.save(material, path) != OK:
		push_error("Falha ao gravar %s" % path)
		_failed = true
	material.take_over_path(path)
	return material


func _style(surface: String, values: Dictionary = {}) -> Resource:
	var style: Resource = _style_script.new()
	style.set(&"match", surface)
	for key: StringName in values:
		style.set(key, values[key])
	return style


# Sobrancelha, cílios e brilho do olho: recorte fino, sem contorno.
func _face_details() -> Array[Resource]:
	var details: Array[Resource] = []
	for surface: String in ["EyeHighlight", "FaceBrow", "FaceEyeline", "EyeWhite", "FaceMouth"]:
		details.append(_style(surface, {&"outline": false, &"alpha_cut": 0.35}))
	return details


# Raiz do modelo com o corpo humano dentro, girado para olhar para -Z.
func _new_look(look_name: String, height_scale: float, styles: Array[Resource]) -> Node3D:
	var root := Node3D.new()
	root.name = look_name
	root.set_script(_model_script)
	var body := (load(BODY_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	body.name = "Body"
	body.rotation.y = PI
	body.scale = Vector3.ONE * height_scale
	root.add_child(body, true)
	var libraries: Dictionary[StringName, AnimationLibrary] = {}
	for prefix: StringName in LIBRARIES:
		libraries[prefix] = load(LIBRARIES[prefix]) as AnimationLibrary
	root.set(&"libraries", libraries)
	var typed: Array[CharacterSurfaceStyle] = []
	for style: Resource in styles:
		typed.append(style as CharacterSurfaceStyle)
	root.set(&"styles", typed)
	root.set(&"idle_animation", &"p/Idle")
	root.set(&"walk_animation", &"p/Walk")
	root.set(&"run_animation", &"p/Jog_Fwd")
	root.set(&"hit_animations", [&"p/Hit_Chest", &"p/Hit_Head"] as Array[StringName])
	root.set(&"launched_animation", &"p/Hit_Knockback")
	root.set(&"down_animation", &"p/Death01")
	root.set(&"run_reference_speed", 3.6)
	return root


func _attacks(root: Node3D, table: Dictionary[StringName, StringName], default_attack: StringName,
		windup: StringName) -> void:
	var impacts: Dictionary[StringName, float] = {}
	for animation: StringName in table.values() + [default_attack]:
		if IMPACTS.has(animation):
			impacts[animation] = IMPACTS[animation]
	root.set(&"attack_animations", table)
	root.set(&"attack_impacts", impacts)
	root.set(&"default_attack", default_attack)
	root.set(&"windup_animation", windup)


func _skeleton(root: Node3D) -> Skeleton3D:
	return root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D


# Suporte preso a um osso do corpo. Os filhos são posicionados em coordenadas do
# modelo em repouso (pose em T, frente +Z, mão direita em -X, metros): absolutas,
# ou relativas ao osso com `at_bone`.
func _attach(root: Node3D, bone: String, holder_name: String, at_bone: bool = false) -> Node3D:
	var skeleton := _skeleton(root)
	var attachment := BoneAttachment3D.new()
	attachment.name = holder_name
	root.add_child(attachment, true)
	attachment.bone_name = bone
	attachment.bone_idx = skeleton.find_bone(bone)
	attachment.use_external_skeleton = true
	attachment.external_skeleton = NodePath("../Body/%s" % skeleton.name)
	var rest := skeleton.get_bone_global_rest(attachment.bone_idx)
	var holder := Node3D.new()
	holder.name = "Holder"
	holder.transform = rest.affine_inverse()
	if at_bone:
		holder.transform *= Transform3D(Basis.IDENTITY, rest.origin)
	attachment.add_child(holder, true)
	return holder


func _part(parent: Node, part_name: String, mesh: PrimitiveMesh, at: Vector3, material: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	mesh.material = material
	node.mesh = mesh
	node.position = at
	node.rotation = rot
	parent.add_child(node, true)
	return node


func _tube(parent: Node, part_name: String, at: Vector3, top: float, bottom: float, height: float,
		material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 1
	return _part(parent, part_name, mesh, at, material, rot)


func _cube(parent: Node, part_name: String, at: Vector3, size: Vector3, material: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, part_name, mesh, at, material, rot)


# Dono = raiz da cena. Não desce em cenas instanciadas (o corpo), que ficam por referência.
func _own(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own(child, root)


func _save(root: Node3D, file: String) -> void:
	_own(root, root)
	var scene := PackedScene.new()
	var error := scene.pack(root)
	if error == OK:
		error = ResourceSaver.save(scene, "%s/%s.tscn" % [LOOKS_DIR, file])
	if error != OK:
		push_error("Falha ao gravar %s (%d)" % [file, error])
		_failed = true
	else:
		print("OK | %s/%s.tscn gravada" % [LOOKS_DIR, file])
	root.free()


# --- Vaia: brigão de torcida paga, cabeça raspada e bandana -------------------------------

func _build_vaia() -> Node3D:
	var yellow := Color(0.98, 0.76, 0.10)
	var styles: Array[Resource] = [
		_style("Hair", {&"hidden": true}),
		_style("Face_00_SKIN", {&"skin_split": true, &"color": Color(0.3, 0.16, 0.14), &"recolor": 1.0, &"gain": 14.0,
				&"mask": Rect2(0.0, 0.665, 1.0, 0.335), &"mask_color": yellow}),
		_style("Body_00_SKIN", {&"skin_split": true, &"color": Color(0.13, 0.11, 0.13), &"recolor": 1.0, &"gain": 4.0}),
		_style("Tops_01_CLOTH_01", {&"color": Color(0.5, 0.07, 0.09), &"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_02", {&"color": yellow, &"recolor": 1.0, &"gain": 1.6}),
		_style("Bottoms", {&"color": Color(0.3, 0.27, 0.34), &"recolor": 1.0, &"gain": 6.0}),
		_style("Shoes", {&"color": Color(0.85, 0.3, 0.25), &"recolor": 1.0, &"gain": 6.0}),
		_style("EyeIris", {&"color": Color(1.0, 0.16, 0.1), &"recolor": 1.0, &"gain": 2.2, &"outline": false}),
	]
	styles.append_array(_face_details())
	var root := _new_look("Vaia", 1.0, styles)
	root.set(&"skin_tones", [Color.WHITE, Color(0.84, 0.72, 0.64), Color(0.62, 0.48, 0.4)] as Array[Color])
	root.set(&"height_jitter", 0.04)
	_attacks(root, {
		&"grunt_attack": &"p/Punch_Cross", &"vaia_jab": &"p/Punch_Jab",
		&"vaia_cross": &"p/Punch_Cross", &"vaia_hook": &"m/side_kick",
	}, &"p/Punch_Cross", &"p/Punch_Enter")

	var horn := _material("vaia_horn", yellow)
	var rim := _material("vaia_rim", Color(0.86, 0.13, 0.13), false)
	var dark := _material("vaia_dark", Color(0.09, 0.07, 0.10))
	# Megafone atravessado nas costas.
	var back := _attach(root, "UpperChest", "BackGear")
	var megaphone := Node3D.new()
	megaphone.name = "Megaphone"
	megaphone.position = Vector3(0.0, 1.17, -0.17)
	megaphone.rotation = Vector3(0.0, 0.0, 0.9)
	back.add_child(megaphone, true)
	_tube(megaphone, "Cone", Vector3.ZERO, 0.11, 0.035, 0.3, horn)
	_tube(megaphone, "Rim", Vector3(0, 0.16, 0), 0.118, 0.118, 0.025, rim)
	_tube(megaphone, "Grip", Vector3(0, -0.19, 0), 0.03, 0.03, 0.09, dark)
	return root


# --- Puxador: o chefe da torcida que fecha a onda da praça (tarefa 016) ---------------------

func _build_puxador() -> Node3D:
	var gold := Color(1.0, 0.72, 0.12)
	var red := Color(0.9, 0.12, 0.1)
	var styles: Array[Resource] = [
		_style("Hair", {&"color": red, &"recolor": 1.0, &"gain": 22.0}),
		_style("Face_00_SKIN", {&"skin_split": true, &"skin_tint": Color(0.8, 0.66, 0.58), &"color": red, &"recolor": 1.0,
				&"gain": 22.0, &"mask": Rect2(0.0, 0.665, 1.0, 0.335), &"mask_color": Color(0.06, 0.05, 0.07)}),
		_style("Body_00_SKIN", {&"skin_split": true, &"skin_tint": Color(0.8, 0.66, 0.58), &"color": gold,
				&"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_01", {&"color": Color(0.07, 0.06, 0.08), &"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_02", {&"color": Color(0.5, 0.07, 0.09), &"recolor": 1.0, &"gain": 1.6}),
		_style("Shoes", {&"color": gold, &"recolor": 1.0, &"gain": 6.0}),
		_style("EyeIris", {&"color": gold, &"recolor": 1.0, &"gain": 2.6, &"outline": false, &"unlit": true}),
	]
	styles.append_array(_face_details())
	var root := _new_look("Puxador", 1.18, styles)
	_attacks(root, {
		&"grunt_attack": &"p/Punch_Cross", &"vaia_jab": &"p/Punch_Jab", &"vaia_cross": &"p/Punch_Cross",
		&"vaia_hook": &"m/side_kick", &"puxador_kick": &"m/low_kick",
	}, &"p/Punch_Cross", &"p/Punch_Enter")
	# Megafone dourado na mão esquerda: é com ele que puxa a vaia.
	var horn := _material("puxador_horn", gold)
	var dark := _material("puxador_dark", Color(0.09, 0.07, 0.10))
	var hand := _attach(root, "LeftHand", "Megaphone", true)
	_tube(hand, "Grip", Vector3(0.07, 0.03, 0.0), 0.022, 0.022, 0.12, dark)
	_tube(hand, "Cone", Vector3(0.07, 0.22, 0.0), 0.12, 0.035, 0.3, horn)
	_tube(hand, "Rim", Vector3(0.07, 0.38, 0.0), 0.128, 0.128, 0.025, dark)
	return root


# --- Paparazzo: Intruso de casaco preto, óculos escuros, câmera e monopé ---------------------

func _build_paparazzo() -> Node3D:
	var magenta := Color(0.95, 0.20, 0.85)
	var blond := Color(0.95, 0.88, 0.62)
	var styles: Array[Resource] = [
		_style("Hair", {&"color": blond, &"recolor": 1.0, &"gain": 22.0}),
		_style("Face_00_SKIN", {&"skin_split": true, &"skin_tint": Color(1.0, 0.95, 0.95), &"color": blond,
				&"recolor": 1.0, &"gain": 22.0}),
		_style("Body_00_SKIN", {&"skin_split": true, &"skin_tint": Color(1.0, 0.95, 0.95), &"color": magenta,
				&"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_01", {&"color": Color(0.07, 0.06, 0.09), &"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_02", {&"color": Color(0.2, 0.09, 0.3), &"recolor": 1.0, &"gain": 1.6}),
		_style("EyeIris", {&"color": magenta, &"recolor": 1.0, &"gain": 2.2, &"outline": false}),
	]
	styles.append_array(_face_details())
	var root := _new_look("Paparazzo", 1.12, styles)
	root.set(&"expression_weight", 0.5)
	_attacks(root, {
		&"intruder_attack": &"p/Sword_Regular_B", &"paparazzo_flash_1": &"p/Sword_Regular_A",
		&"paparazzo_flash_2": &"p/Sword_Regular_B", &"paparazzo_flash_3": &"p/Sword_Attack",
	}, &"p/Sword_Regular_B", &"p/Sword_Idle")

	var black := _material("paparazzo_black", Color(0.05, 0.05, 0.07))
	var black_flat := _material("paparazzo_black_flat", Color(0.03, 0.03, 0.05), false)
	var accent := _material("paparazzo_accent", magenta, false)
	var lens := _material("paparazzo_lens", magenta, false, true)
	var flash := _material("paparazzo_flash", Color(1.0, 0.95, 0.78), false, true)
	# Óculos escuros com um reflexo magenta.
	var head := _attach(root, "Head", "Glasses")
	for side: float in [-1.0, 1.0]:
		_cube(head, "Lens", Vector3(side * 0.034, 1.458, 0.074), Vector3(0.06, 0.042, 0.02), black_flat)
		_cube(head, "Arm", Vector3(side * 0.068, 1.462, 0.02), Vector3(0.006, 0.01, 0.12), black_flat)
	_cube(head, "Bridge", Vector3(0, 1.466, 0.076), Vector3(0.02, 0.008, 0.018), black_flat)
	_cube(head, "Glint", Vector3(0.04, 1.468, 0.085), Vector3(0.022, 0.006, 0.002), lens)
	# Câmera pendurada no peito.
	var chest := _attach(root, "UpperChest", "Camera")
	_cube(chest, "Body", Vector3(0, 1.1, 0.135), Vector3(0.13, 0.085, 0.06), black)
	_tube(chest, "LensBarrel", Vector3(0, 1.1, 0.19), 0.036, 0.04, 0.06, black, Vector3(PI * 0.5, 0, 0))
	_tube(chest, "LensGlass", Vector3(0, 1.1, 0.222), 0.028, 0.028, 0.006, lens, Vector3(PI * 0.5, 0, 0))
	_cube(chest, "Flash", Vector3(0.035, 1.16, 0.13), Vector3(0.05, 0.035, 0.04), flash)
	for side: float in [-1.0, 1.0]:
		_cube(chest, "Strap", Vector3(side * 0.05, 1.225, 0.105), Vector3(0.016, 0.21, 0.008), accent, Vector3(0.28, 0, side * -0.2))
	# Monopé com flash na ponta: a "espada" dos golpes dele.
	var hand := _attach(root, "RightHand", "Monopod", true)
	_tube(hand, "Pole", Vector3(-0.07, 0.4, 0.0), 0.012, 0.015, 1.0, black)
	_cube(hand, "Bulb", Vector3(-0.07, 0.94, 0.0), Vector3(0.08, 0.1, 0.08), flash)
	return root


# --- A Montadora: chefe de cabelo branco, casaco branco e lâminas de tesoura ----------------

func _build_montadora() -> Node3D:
	var cyan := Color(0.02, 0.95, 0.96)
	var white := Color(0.95, 0.96, 1.0)
	var styles: Array[Resource] = [
		_style("Hair", {&"color": white, &"recolor": 1.0, &"gain": 30.0}),
		_style("Face_00_SKIN", {&"skin_split": true, &"skin_tint": Color(0.98, 0.93, 0.96), &"color": white,
				&"recolor": 1.0, &"gain": 30.0}),
		_style("Body_00_SKIN", {&"skin_split": true, &"skin_tint": Color(0.98, 0.93, 0.96), &"color": Color(0.1, 0.1, 0.13),
				&"recolor": 1.0, &"gain": 4.0}),
		_style("Tops_01_CLOTH_01", {&"color": white, &"recolor": 1.0, &"gain": 3.0}),
		_style("Tops_01_CLOTH_02", {&"color": Color(0.04, 0.04, 0.06)}),
		_style("EyeIris", {&"color": cyan, &"recolor": 1.0, &"gain": 3.0, &"outline": false, &"unlit": true}),
	]
	styles.append_array(_face_details())
	var root := _new_look("Montadora", 1.45, styles)
	root.set(&"expression_weight", 0.7)
	root.set(&"walk_animation", &"p/Walk_Formal")
	_attacks(root, {
		&"corte_1": &"p/Sword_Regular_A", &"corte_2": &"p/Sword_Regular_B", &"corte_3": &"p/Sword_Attack",
		&"investida": &"p/Sword_Attack", &"recorte": &"p/OverhandThrow",
	}, &"p/Sword_Regular_B", &"p/Sword_Idle")

	var steel := _material("montadora_white", white)
	var edge := _material("montadora_cyan", cyan, false, true)
	var film := _material("montadora_film", Color(0.025, 0.025, 0.035))
	# Uma lâmina de tesoura em cada mão, com fio ciano.
	for side: float in [-1.0, 1.0]:
		var hand := _attach(root, "RightHand" if side < 0.0 else "LeftHand", "BladeR" if side < 0.0 else "BladeL", true)
		var blade := PrismMesh.new()
		blade.size = Vector3(0.07, 0.5, 0.016)
		_part(hand, "Blade", blade, Vector3(side * 0.07, 0.3, 0.0), steel)
		_cube(hand, "Edge", Vector3(side * 0.07, 0.28, 0.022), Vector3(0.008, 0.44, 0.006), edge, Vector3(-0.07, 0, 0))
		_tube(hand, "Ring", Vector3(side * 0.07, 0.02, 0.0), 0.03, 0.03, 0.02, film, Vector3(0, 0, PI * 0.5))
	return root
