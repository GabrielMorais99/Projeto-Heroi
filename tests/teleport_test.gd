extends SceneTree

const ORIGIN := Vector3(0.0, 0.01, 0.0)
const FRONT := Vector3.FORWARD

var player: CharacterBody3D
var first: CharacterBody3D
var second: CharacterBody3D
var dimension: Node
var failed := false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste dos teleportes excedeu 60 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _box(center: Vector3, extent: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extent
	collider.shape = shape
	block.add_child(collider)
	block.position = center
	current_scene.add_child(block)
	return block


func _has_paper(body: Node) -> bool:
	var meshes := body.get_node("Visual/Model").find_children("*", "GeometryInstance3D", true, false)
	for mesh: Node in meshes:
		var overlay := (mesh as GeometryInstance3D).material_overlay as ShaderMaterial
		if not overlay or overlay.shader.resource_path != "res://shaders/paper_hero.gdshader":
			return false
	return not meshes.is_empty()


func _place(body: CharacterBody3D, spot: Vector3) -> void:
	body.global_position = spot
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()


func _grunt(spot: Vector3) -> CharacterBody3D:
	var body := load("res://scenes/enemies/enemy_grunt.tscn").instantiate() as CharacterBody3D
	body.position = spot
	current_scene.add_child(body)
	# Mantém a geometria do ensaio entre lançamentos sem a perseguição da IA.
	body.set_physics_process(false)
	return body


func _cast(id: StringName) -> bool:
	var caster: Node = player.edits
	for i in caster.slots.size():
		if caster.slots[i].id == id:
			caster.cycle(i - caster.selected)
			return caster.try_cast()
	return false


func _run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	dimension = root.get_node("Dimension")
	_box(Vector3.DOWN, Vector3(100, 2, 100))
	player = load("res://scenes/player/player.tscn").instantiate()
	current_scene.add_child(player)
	first = _grunt(ORIGIN + FRONT * 6.0)
	second = _grunt(ORIGIN + Vector3.RIGHT * 20.0)
	await physics_frame
	await physics_frame
	_place(player, ORIGIN)
	await _check_blinks()
	await _check_swap_mark()
	await _check_paste()
	await _check_blocked()
	await _check_layers_and_cleanup()
	_check(is_equal_approx(Engine.time_scale, 1.0), "escala de tempo final %.2f" % Engine.time_scale)
	quit(1 if failed else 0)


func _check_blinks() -> void:
	var before := player.global_position - first.global_position
	_check(_cast(&"blink"), "Teleporte alcançou o capanga a 6 m")
	var after := player.global_position - first.global_position
	_check(after.dot(before) < 0.0 and after.length() <= player.blink_gap + 0.2, "reapareceu atrás do capanga a %.2f m" % after.length())
	_check(first.state == first.State.HITSTUN and player.facing_direction.dot(-after.normalized()) > 0.98, "capanga atordoado e herói virado para ele")
	_place(second, player.global_position + FRONT * 5.0)
	_check(not _cast(&"blink"), "Teleporte respeitou a recarga imediata")
	await _wait(0.4)
	_check(_cast(&"blink") and second.state == second.State.HITSTUN, "segundo Teleporte atingiu outro capanga após 0,4 s")


func _check_swap_mark() -> void:
	_place(player, ORIGIN)
	_place(first, ORIGIN + FRONT * 5.0)
	_place(second, ORIGIN + Vector3.RIGHT * 20.0)
	var here := player.global_position
	var there := first.global_position
	_check(_cast(&"swap"), "Trocar encontrou o inimigo mirado")
	_check(player.global_position.distance_to(there) <= 0.3 and first.global_position.distance_to(here) <= 0.3, "herói e alvo trocaram de posição")
	_check(first.state == first.State.HITSTUN and is_equal_approx(first._state_left, 0.5), "Trocar atordoou por 0,5 s")
	var mark := player.global_position
	_check(_cast(&"mark"), "criou a marca")
	var marker: MeshInstance3D = player.mark_marker
	var power: Resource = player.edits.slots[player.edits.selected]
	_check(is_instance_valid(marker) and marker.get_parent() == current_scene and power.display_label(player) == "Retorno", "âncora no cenário e slot Retorno")
	_place(player, mark + Vector3.RIGHT * 8.0)
	await _wait(0.32)
	_check(_cast(&"mark") and player.global_position.distance_to(mark) <= 0.3, "voltou à marca após andar 8 m")
	await process_frame
	await process_frame
	_check(not is_instance_valid(marker) and power.display_label(player) == "Âncora", "marcador removido e slot Âncora")
	await _wait(0.35)
	_check(not _cast(&"mark"), "a volta tem recarga maior que a marcação")


func _check_paste() -> void:
	_place(player, ORIGIN)
	_place(first, ORIGIN + FRONT * 7.0)
	_place(second, ORIGIN + Vector3.RIGHT * 20.0)
	_check(not _cast(&"teleport"), "sem vítima recente nem próxima, a cola não entra em mira")
	player._on_attack_hit(player.move_set.ground_light, first.get_node("Hurtbox"))
	var target: Node = first.get_node("EditTarget")
	_check(_cast(&"teleport") and target.frozen and is_equal_approx(Engine.time_scale, 0.2), "vítima recente recortada e tempo em 0,2")
	var original := first.global_position
	var cancel := InputEventAction.new()
	cancel.action = &"dimension_shift"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await physics_frame
	await physics_frame
	var release := InputEventAction.new()
	release.action = &"dimension_shift"
	Input.parse_input_event(release)
	_check(player.paste_aim == null and not target.frozen and first.global_position.is_equal_approx(original), "Q cancelou a mira no lugar original")
	var floor_point := Vector3.RIGHT * 6.0
	if _cast(&"teleport") and player.paste_aim != null:
		player.paste_aim.paste_at(floor_point, Vector3.UP)
	_check(first.global_position.distance_to(floor_point + Vector3.UP * 2.5) < 0.1 and first.state == first.State.HITSTUN, "colou a 2,5 m do chão sem recarga pelo cancelamento")
	_check(not target.frozen and is_equal_approx(Engine.time_scale, 1.0), "cola liberou o capanga e restaurou o tempo")
	await _wait(1.55)
	var wall := _box(Vector3(6.5, 2.0, 0), Vector3(1, 4, 8))
	await physics_frame
	_place(first, ORIGIN + FRONT * 3.0)
	first.set_physics_process(true)
	_check(_cast(&"teleport"), "abriu a mira para a parede")
	if player.paste_aim != null:
		player.paste_aim.paste_at(Vector3(6, 1, 0), Vector3.LEFT)
	var pinned := first.global_position
	_check(first.wall_pinned and _has_paper(first), "virou cartaz com o traço de papel depois da mira fechar")
	await _wait(1.0)
	_check(absf(pinned.y - 1.6) < 0.1 and first.global_position.distance_to(pinned) < 0.05, "colado na parede a 1,6 m por pelo menos 1 s")
	await _wait(0.7)
	_check(first.wall_pinned and first.global_position.distance_to(pinned) < 0.05, "continua colado depois de 1,7 s")
	var peel: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	peel.damage = 1.0
	peel.hitstun = 0.2
	peel.knockback_world = Vector3.RIGHT * 9.0
	peel.layer = dimension.layer
	var peeled: bool = first.get_node("Hurtbox").receive_hit(peel)
	_check(peeled and not first.wall_pinned and first.state == first.State.LAUNCHED
			and first.velocity.dot(Vector3.LEFT) > 0.0 and first.velocity.y > 0.0, "um golpe descolou o cartaz lançado para fora da parede")
	first.set_physics_process(false)
	first._set_state(first.State.IDLE)
	wall.free()
	_place(first, ORIGIN + FRONT * 3.0)
	var top_hp: float = first.health.current
	var bottom_hp: float = second.health.current
	_check(_cast(&"teleport"), "abriu a mira de impacto")
	if player.paste_aim != null:
		player.paste_aim.paste_at(second.global_position, Vector3.UP, second)
	_check(is_equal_approx(first.health.current, top_hp - 10) and is_equal_approx(second.health.current, bottom_hp - 10), "o impacto causou 10 de dano aos dois")
	_check(first.state == first.State.HITSTUN and second.state == second.State.HITSTUN and is_equal_approx(second._state_left, 0.8), "impacto atordoou os dois capangas")


func _check_blocked() -> void:
	_place(player, ORIGIN)
	_place(first, ORIGIN + FRONT * 6.0)
	_place(second, ORIGIN + Vector3.RIGHT * 20.0)
	var wall := _box(Vector3(0, 2, -8.5), Vector3(6, 4, 4))
	await physics_frame
	await physics_frame
	var before := player.global_position
	_check(not _cast(&"blink") and before.distance_to(player.global_position) < 0.05, "parede atrás do alvo bloqueou o piscar")
	wall.free()
	await physics_frame
	_check(_cast(&"blink"), "piscar bloqueado não gastou recarga")


func _check_layers_and_cleanup() -> void:
	await _wait(1.55)
	_place(player, ORIGIN + Vector3(1, 0, 4))
	_place(first, player.global_position + FRONT * 2.0)
	_place(second, ORIGIN + Vector3.RIGHT * 20.0)
	var saved := player.global_position
	_check(_cast(&"mark") and player.mark_layer == 0, "marca guardou a camada de origem")
	_check(_cast(&"teleport"), "abriu a mira antes da troca de camada")
	dimension.plane_origin = Vector3.ZERO
	dimension.plane_axis = Vector3.RIGHT
	dimension.force_layer(1)
	_check(player.paste_aim == null and not first.get_node("EditTarget").frozen and is_equal_approx(Engine.time_scale, 1.0), "a troca de camada cancelou a mira")
	_check(player.aimed_enemy() == null, "a mira ignorou os capangas da outra camada")
	await _wait(0.35)
	_place(player, Vector3.RIGHT * 9.0)
	_check(_cast(&"mark") and dimension.layer == 1 and player.global_position.distance_to(dimension.project_to_plane(saved)) < 0.3, "Voltar projetou a marca do Real no plano atual")
	dimension.force_layer(0)
	_place(first, player.global_position + FRONT * 2.0)
	var start := Time.get_ticks_msec()
	_check(_cast(&"teleport"), "abriu a mira para confirmação automática")
	while player.paste_aim != null and Time.get_ticks_msec() - start < 4000:
		await physics_frame
	_check(player.paste_aim == null and Time.get_ticks_msec() - start >= 2450 and is_equal_approx(Engine.time_scale, 1.0), "mira confirmou após 2,5 s reais")
	await _wait(1.55)
	_place(first, player.global_position + FRONT * 2.0)
	_check(_cast(&"mark") and _cast(&"teleport"), "marca e mira ativas antes da morte")
	player.health.damage(player.health.current)
	_check(player.paste_aim == null and not first.get_node("EditTarget").frozen, "morte liberou o alvo recortado")
	await _wait(1.1)
	_check(player.mark_marker == null and not player.health.is_dead(), "respawn apagou a marca")
