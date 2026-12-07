extends SceneTree

var _failures: int = 0
var _finished: Array = []
var _attacks: int = 0


func _check(ok: bool, description: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", description])
	if not ok:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node = load("res://scenes/survival.tscn").instantiate()
	var rounds: Node = arena.get_node(^"SurvivalDirector")
	rounds.record_path = ""
	root.add_child(arena)
	current_scene = arena
	await physics_frame
	await physics_frame
	await physics_frame
	var director: Node = arena.get_node(^"CinematicDirector")
	var opening: Cinematic = director.opening
	var hero: CharacterBody3D = arena.get_node(^"Player")
	var camera := root.get_camera_3d()
	var hud: CanvasLayer = arena.get_node(^"HUD")
	var controls: Node = hero.get_node(^"ControlsPanel")
	var panel: CanvasLayer = rounds.get_node(^"SurvivalLayer")
	_check(not director.is_playing(), "a abertura automática respeita o teste com -s")
	_check_opening(opening, hero)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capturas="):
			await _capture_opening(director, arg.trim_prefix("--capturas="))
			quit(_failures)
			return

	director.cinematic_finished.connect(func(film: Cinematic, skipped: bool) -> void:
		_finished.append([film, skipped]))
	hero.get_node(^"AttackRunner").attack_started.connect(func(_attack: Resource) -> void:
		_attacks += 1)
	var short_film := Cinematic.new()
	var walk := opening.shots[2].duplicate() as CinematicShot
	walk.duration = 0.45
	walk.hero_from = Vector3(0, 0.05, 8.675)
	var card := opening.shots[3].duplicate() as CinematicShot
	card.duration = 0.3
	card.transition = CinematicShot.Transition.BLEND
	var portrait := card.duplicate() as CinematicShot
	portrait.card = null
	short_film.shots.assign([portrait, walk, card])
	var node_count_before := director.get_child_count()
	var controls_were_visible: bool = controls.visible
	controls.visible = false
	var timer_before: float = rounds._timer
	var before_play := hero.global_position
	director.play(short_film)
	_check(director.current_shot() == 0 and hero.global_position.is_equal_approx(before_play),
			"plano inicial em HERO preserva a posição do herói antes da caminhada")
	_check(rounds.process_mode == Node.PROCESS_MODE_DISABLED and not hud.visible and not panel.visible,
			"intervalo suspenso e interface recolhida")
	_check(root.get_camera_3d().get_parent() == director and not hero.is_physics_processing()
			and not hero.is_processing_input(), "diretor assume a câmera, a entrada e a física")
	var attack := InputEventAction.new()
	attack.action = &"attack_light"
	attack.pressed = true
	Input.parse_input_event(attack)
	for tick in Engine.physics_ticks_per_second:
		await physics_frame
		if director.current_shot() == 1:
			break
	_check(director.current_shot() == 1, "passa do retrato à caminhada")
	for tick in roundi(0.30 * Engine.physics_ticks_per_second):
		await physics_frame
	attack.pressed = false
	Input.parse_input_event(attack)
	var pockets: Array = hero.get_node(^"Visual/Model/Hero")._pockets
	_check(pockets.size() == 2 and pockets.all(func(pose: SkeletonModifier3D) -> bool:
		return pose.influence > 0.5), "anda com as duas mãos nos bolsos")
	_check(absf(Vector2(hero.velocity.x, hero.velocity.z).length() - 1.5) < 0.05
			and hero.position.z < walk.hero_from.z, "percorre o trilho a 1,5 m/s")
	_check(is_equal_approx(rounds._timer, timer_before) and _attacks == 0,
			"o intervalo permanece congelado e o ataque é absorvido")
	var saw_card := false
	for tick in 120:
		await physics_frame
		if director.current_shot() == 2 and not saw_card and director._overlay.card == card.card:
			saw_card = true
			var expected := hero.global_position + card.rail_from
			_check(root.get_camera_3d().global_position.distance_to(expected) < 0.05,
					"cartão com BLEND já congela na pose do próprio plano")
		if not director.is_playing():
			break
	_check(saw_card and _finished == [[short_film, false]], "mostra o cartão e termina naturalmente")
	_check(hero.position.distance_to(walk.hero_to) <= 0.1 and hero.is_physics_processing()
			and hero.is_processing_input(), "herói entregue ao controle no fim do trecho")
	_check(rounds.can_process() and hud.visible and panel.visible and not controls.visible
			and root.get_camera_3d() == camera, "restaura câmera, intervalo e visibilidade anterior")
	controls.visible = controls_were_visible
	await process_frame
	await process_frame
	_check(director.get_child_count() == node_count_before, "corte natural libera câmera e interface")

	director.play(opening)
	for tick in Engine.physics_ticks_per_second:
		await physics_frame
	var before_skip: float = rounds._timer
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await process_frame
	await process_frame
	_check(not director.is_playing() and _finished.back() == [opening, true],
			"Enter pula em até dois quadros")
	_check(hero.position.distance_to(Vector3(0, 0.05, 8)) < 0.1
			and hero.facing_direction.dot(Vector3.FORWARD) > 0.999,
			"pular antes da caminhada põe o herói na marca final olhando para −z")
	_check(root.get_camera_3d() == camera and director.get_child_count() == node_count_before,
			"pular devolve a câmera e libera todos os nós da cinemática")
	await process_frame
	_check(rounds.phase == 0 and rounds._timer < before_skip and hud.visible and panel.visible,
			"Enter preserva o intervalo e o relógio do round volta a contar")
	var restarted: Node = director.get_script().new()
	restarted.opening = opening
	arena.add_child(restarted)
	restarted.call(&"_play_opening")
	_check(not restarted.is_playing(), "uma nova instância respeita a abertura já exibida")
	arena.queue_free()
	await process_frame
	await process_frame
	quit(1 if _failures else 0)


func _check_opening(film: Cinematic, hero: CharacterBody3D) -> void:
	_check(film.shots.size() == 4 and film.fade_in > 0, "quatro planos com abertura de preto")
	var total := 0.0
	var position_at_shot := hero.position
	for shot in film.shots:
		if shot.hero_walk:
			position_at_shot = shot.hero_from
			break
	var natural_walk := false
	for i in film.shots.size():
		var shot := film.shots[i]
		total += shot.duration
		if shot.hero_walk:
			var speed := shot.hero_from.distance_to(shot.hero_to) / shot.duration
			natural_walk = natural_walk or (speed >= 1.2 and speed <= 2.0)
			for height: float in [0.5, 1.2]:
				var offset := Vector3.UP * height
				var path_ray := PhysicsRayQueryParameters3D.create(shot.hero_from + offset,
						shot.hero_to + offset, 1, [hero.get_rid()])
				path_ray.hit_from_inside = true
				var obstacle := hero.get_world_3d().direct_space_state.intersect_ray(path_ray)
				_check(obstacle.is_empty(), "caminhada livre a %.1f m no plano %d (%s)" % [
						height, i + 1, obstacle.get("collider", "livre")])
		for end in [false, true]:
			if shot.hero_walk:
				position_at_shot = shot.hero_to if end else shot.hero_from
			var origin := shot.rail_to if end else shot.rail_from
			var target := shot.look_to if end else shot.look_from
			if shot.rail_space == CinematicShot.Space.HERO:
				origin += position_at_shot
			if shot.look_space == CinematicShot.Space.HERO:
				target += position_at_shot
			var ray := PhysicsRayQueryParameters3D.create(origin, target, 1, [hero.get_rid()])
			ray.hit_from_inside = true
			var hit := hero.get_world_3d().direct_space_state.intersect_ray(ray)
			_check(hit.is_empty(), "visada livre no %s do plano %d (%s)" % [
					"fim" if end else "início", i + 1, hit.get("collider", "livre")])
	var card := film.shots.back().card as CinematicCard
	_check(card and not card.title.is_empty() and not card.subtitle.is_empty()
			and not card.phrase.is_empty(), "cartão final com os três textos")
	_check(natural_walk and total >= 12 and total <= 20
			and position_at_shot.distance_to(Vector3(0, 0.05, 8)) < 0.1,
			"velocidade de caminhada, posição final e duração da abertura")


## Com janela e -- --capturas=PASTA, registra o quadro central de cada plano.
func _capture_opening(director: Node, folder: String) -> void:
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(folder) != OK:
		_check(false, "a captura precisa de janela e pasta gravável")
		return
	var names := ["01-cidade", "02-indice", "03-caminhada", "04-cartao"]
	director.play(director.opening)
	var captured := 0
	while director.is_playing():
		await RenderingServer.frame_post_draw
		var index: int = director.current_shot()
		if index == captured and director._elapsed >= director.opening.shots[index].duration * 0.5:
			var image := root.get_texture().get_image()
			var path := folder.path_join(names[index] + ".png")
			_check(image != null and image.save_png(path) == OK, "captura em " + path)
			captured += 1
	_check(captured == names.size(), "captura dos quatro planos, incluindo o cartão")
