extends SceneTree

# Tarefa 019: página de quadrinho no 2D.

var _fails: int = 0


func _check(ok: bool, label: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", label])
	if not ok:
		_fails += 1


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	var dimension := root.get_node("Dimension")
	var player = get_first_node_in_group(&"player")
	var page = main.get_node("ComicPage")
	_check(not page.page_visible, "página oculta no Real")
	dimension.request_shift_to(2, player.global_position, Vector3.RIGHT)
	await process_frame
	_check(page.page_visible, "página aparece ao estalar para o 2D")
	_check(page._title.text.contains(dimension.layer_name(2).to_upper()), "título com o nome da dimensão (%s)" % page._title.text)
	_check(page.page_number == 1, "primeira página")
	await create_timer(0.6).timeout
	dimension.request_shift_to(1, player.global_position, Vector3.RIGHT)
	await process_frame
	_check(page._title.text.contains(dimension.layer_name(1).to_upper()), "trocar de dimensão troca o título")
	_check(page.page_number == 1, "trocar entre dimensões 2D não muda a página")
	await create_timer(0.6).timeout
	var started := Time.get_ticks_msec()
	dimension.request_shift_to(0, player.global_position, Vector3.RIGHT)
	await process_frame
	_check(not page.page_visible, "voltar ao Real esconde a página")
	while page.is_transitioning() and Time.get_ticks_msec() - started < 2000:
		await process_frame
	var took := (Time.get_ticks_msec() - started) / 1000.0
	_check(took <= 0.4, "rasgo terminou em %.2f s reais" % took)
	await create_timer(0.6).timeout
	dimension.request_shift_to(3, player.global_position, Vector3.RIGHT)
	await process_frame
	_check(page.page_number == 2, "nova entrada no 2D vira a página 2")
	var sound: Label = page.spawn_sound("PÁ!", Vector2(400, 300))
	_check(is_instance_valid(sound), "onomatopeia criada")
	await create_timer(0.6, true, false, true).timeout
	_check(not is_instance_valid(sound), "onomatopeia sumiu em 0,6 s")
	dimension.request_shift_to(0, player.global_position, Vector3.RIGHT)
	await create_timer(0.6).timeout
	# Um golpe de inimigo pode congelar o tempo por um instante (hitstop) bem na hora da
	# medida: espera até 1 s real pelo fim dele. O que importa é o tempo não ficar preso.
	var settle := Time.get_ticks_msec()
	while not is_equal_approx(Engine.time_scale, 1.0) and Time.get_ticks_msec() - settle < 1000:
		await process_frame
	_check(is_equal_approx(Engine.time_scale, 1.0), "escala de tempo %.2f" % Engine.time_scale)
	quit(1 if _fails > 0 else 0)
