extends SceneTree

# Tarefa 050: público nas bordas da praça, atrás de faixas de isolamento. Monta
# sem nascer dentro de sólido, foge dos golpes e volta, fotografa os golpes fortes,
# vira torcida com nota S e não escreve no MultiMesh parado. Herói parado na faixa
# não faz ninguém ir e voltar como ioiô, e inimigo perto também espanta.

const LIGHT_ATTACK: AttackData = preload("res://data/combat/light_1.tres")
const HEAVY_ATTACK: AttackData = preload("res://data/combat/heavy_1.tres")
const HURTBOX := "res://scripts/combat/hurtbox.gd"
const STAND_SCRIPT := "res://scripts/world/crowd_stand.gd"
const FIGURE_SHADER := "res://shaders/crowd_figure.gdshader"
const TOON := preload("res://shaders/toon.gdshader")
# Valores de CrowdStand.State.
const IDLE: int = 0
const PHOTO: int = 2
const FLEE: int = 3
const RETURN: int = 4
const CHEER: int = 5

# Sem tipos CrowdStand/PlayerController/StyleRank aqui: o script de teste compila
# antes dos autoloads, e eles dependem do Trust (pelo PlayerController).
var _failed: bool = false
var _stands: Array[Node3D] = []
var _roars: Dictionary[Node3D, int] = {}


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	Engine.time_scale = 1.0
	_check(false, "o teste do público excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var grunt_script: Script = load("res://scripts/enemies/enemy_grunt.gd")
	grunt_script.set(&"calm", true)
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var player := arena.get_node("Player") as Node3D
	var crowd := arena.get_node_or_null("Crowd")
	if crowd != null:
		for node: Node in crowd.get_children():
			if node.get_script() != null and (node.get_script() as Script).resource_path == STAND_SCRIPT:
				_stands.append(node as Node3D)
	_check(_stands.size() == 3, "a Arena tem 3 CrowdStand em Crowd (%d)" % _stands.size())
	if _stands.size() != 3:
		quit(1)
		return
	for stand: Node3D in _stands:
		_roars[stand] = 0
		stand.connect(&"roared", func() -> void: _roars[stand] += 1)

	# Colisões da cidade e dos CSG só entram no espaço depois de passos de física.
	for i: int in 4:
		await physics_frame
	_check_layout()
	await _check_flee(player, arena)
	await _check_photo(player, arena)
	await _wait_calm(3.0)
	await _check_cheer()
	await _wait_calm(3.0)
	await _check_writes()
	await _check_personal_space(player)
	await _check_enemy(player, arena)
	grunt_script.set(&"calm", false)
	quit(1 if _failed else 0)


func _check_layout() -> void:
	var space := _stands[0].get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.collision_mask = 1
	for stand: Node3D in _stands:
		var count: int = stand.call(&"figure_count")
		var per_row := floori(float(stand.get(&"length")) / float(stand.get(&"spacing")))
		var expected := per_row * int(stand.get(&"rows"))
		_check(count == expected, "%s tem %d figurantes (length / spacing × rows = %d)" % [stand.name, count, expected])

		var inside := ""
		var ahead := ""
		var worst_z := -INF
		for i: int in count:
			var feet: Vector3 = stand.call(&"figure_position", i)
			query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP)
			var hits := space.intersect_shape(query, 1)
			if not hits.is_empty() and inside.is_empty():
				inside = "nº %d em %s dentro de %s" % [i, feet, (hits[0].collider as Node).name]
			var local_z := stand.to_local(feet).z
			worst_z = maxf(worst_z, local_z)
			if local_z > 0.3 and ahead.is_empty():
				ahead = "nº %d em z local %.2f" % [i, local_z]
		_check(inside.is_empty(), "%s: nenhum figurante dentro de sólido %s" % [stand.name, inside])
		_check(ahead.is_empty(), "%s: todos atrás da faixa (maior z local %.2f) %s" % [stand.name, worst_z, ahead])

		var figures := stand.get_node_or_null("Figures") as MultiMeshInstance3D
		var material := figures.material_override as ShaderMaterial if figures else null
		_check(figures != null and figures.multimesh.instance_count == count
				and figures.multimesh.use_custom_data and material != null
				and material.shader.resource_path == FIGURE_SHADER
				and figures.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"%s: um MultiMesh com custom data e o crowd_figure.gdshader, sem sombra" % stand.name)
		var tape := stand.get_node_or_null("Tape")
		var labels := 0
		var toon_ok := tape != null
		if tape != null:
			for node: Node in tape.find_children("*", "", true, false):
				if node is Label3D and (node as Label3D).text == "ÁREA DA TRANSMISSÃO":
					labels += 1
				elif node is GeometryInstance3D:
					var part := node as GeometryInstance3D
					var toon := part.material_override as ShaderMaterial
					toon_ok = toon_ok and toon != null and toon.shader == TOON \
							and toon.get_shader_parameter(&"scenery") \
							and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_check(toon_ok, "%s: faixa e postes no toon de cenário, sem sombra" % stand.name)
		_check(labels >= 2 and labels % 2 == 0, "%s: %d textos \"ÁREA DA TRANSMISSÃO\" na fita" % [stand.name, labels])
		_check(stand.find_children("*", "CollisionObject3D", true, false).is_empty(), "%s: sem colisão" % stand.name)


func _check_flee(player: Node3D, arena: Node) -> void:
	var north := _stand("North")
	# Herói perto do trecho norte (longe do espaço pessoal) e golpe 2 m à frente da faixa.
	player.global_position = north.to_global(Vector3(0.0, 0.05, 5.0))
	player.set(&"velocity", Vector3.ZERO)
	player.reset_physics_interpolation()
	await physics_frame
	await physics_frame
	var target := (load(HURTBOX) as GDScript).new() as Node3D
	arena.add_child(target)
	target.global_position = north.to_global(Vector3(0.0, 1.0, 3.0))
	var hit := target.global_position
	var radius: float = north.get(&"flee_radius")
	var count: int = north.call(&"figure_count")
	var scared: Array[int] = []
	var before: Dictionary[int, float] = {}
	for i: int in count:
		var distance := _flat(north.call(&"figure_position", i), hit)
		if distance < radius:
			scared.append(i)
			before[i] = distance
	player.emit_signal(&"attack_hit", LIGHT_ATTACK, target)

	var fled := scared.size() > 0
	for i: int in scared:
		fled = fled and int(north.call(&"figure_state", i)) == FLEE
	_check(fled, "%d figurantes no raio do golpe entram em FLEE" % scared.size())
	var calm := true
	for i: int in count:
		if not scared.has(i):
			calm = calm and int(north.call(&"figure_state", i)) != FLEE
	_check(calm, "quem está fora do raio não foge")

	var crossed := -INF
	var start := Time.get_ticks_usec()
	var grew_checked := false
	var flee_time: float = north.get(&"flee_time")
	var deadline := start + int((flee_time + 3.0) * 1_000_000.0)
	while Time.get_ticks_usec() < deadline:
		await process_frame
		for stand: Node3D in _stands:
			for i: int in int(stand.call(&"figure_count")):
				crossed = maxf(crossed, stand.to_local(stand.call(&"figure_position", i)).z)
		if not grew_checked and Time.get_ticks_usec() - start >= 500_000:
			grew_checked = true
			var grew := true
			var least := INF
			for i: int in scared:
				var gain := _flat(north.call(&"figure_position", i), hit) - before[i]
				least = minf(least, gain)
				grew = grew and gain > 0.05
			_check(grew, "em 0,5 s todos se afastaram do golpe (menor ganho %.2f m)" % least)
	_check(crossed <= 0.3, "ninguém passa da faixa (maior z local %.2f)" % crossed)

	var far := 0.0
	var busy := 0
	for i: int in count:
		far = maxf(far, (north.call(&"figure_position", i) as Vector3).distance_to(north.call(&"home_position", i)))
		if int(north.call(&"figure_state", i)) in [FLEE, RETURN]:
			busy += 1
	_check(far < 0.3 and busy == 0,
			"depois de flee_time + 3 s, todos de volta (maior distância de casa %.2f m, %d ainda fora)" % [far, busy])
	target.queue_free()


# Golpe longe do público (fora do raio de fuga, a menos de 30 m), com o tempo do jogo
# parado: a foto sai em tempo real, como o flash dos drones.
func _check_photo(player: Node3D, arena: Node) -> void:
	var north := _stand("North")
	var target := (load(HURTBOX) as GDScript).new() as Node3D
	arena.add_child(target)
	target.global_position = north.to_global(Vector3(0.0, 1.0, 12.0))
	Engine.time_scale = 0.0
	player.emit_signal(&"attack_hit", LIGHT_ATTACK, target)
	var photos := 0
	var deadline := Time.get_ticks_usec() + 300_000
	while Time.get_ticks_usec() < deadline:
		await process_frame
		photos = maxi(photos, _count(PHOTO))
	_check(photos == 0, "golpe leve não faz ninguém fotografar")

	player.emit_signal(&"attack_hit", HEAVY_ATTACK, target)
	var started := Time.get_ticks_usec()
	deadline = started + 300_000
	while _count(PHOTO) == 0 and Time.get_ticks_usec() < deadline:
		await process_frame
	var took := (Time.get_ticks_usec() - started) / 1000.0
	_check(_count(PHOTO) >= 1, "golpe forte põe %d figurantes em PHOTO em %.0f ms, com o tempo do jogo parado" % [_count(PHOTO), took])
	_check(_count(FLEE) == 0, "golpe a 12 m da faixa não faz ninguém fugir")
	Engine.time_scale = 1.0
	target.queue_free()


func _check_cheer() -> void:
	var found := root.find_children("*", "StyleRank", true, false)
	_check(not found.is_empty(), "a Arena tem um StyleRank")
	if found.is_empty():
		return
	var style := found[0]
	var per_rank: float = style.get(&"points_per_rank")
	style.call(&"add", per_rank * 4.8)
	_check(int(style.call(&"rank")) >= 5, "nota de estilo no índice %d (5 = S)" % int(style.call(&"rank")))
	var started := Time.get_ticks_usec()
	var deadline := started + 500_000
	var all_cheer := false
	while Time.get_ticks_usec() < deadline:
		await process_frame
		all_cheer = _all_cheering()
		if all_cheer:
			break
	_check(all_cheer, "em até 0,5 s, todo mundo que não foge está em CHEER (%.0f ms)" % ((Time.get_ticks_usec() - started) / 1000.0))
	# Mais uma volta de leituras da nota: o grito não se repete.
	await create_timer(0.6, true, false, true).timeout
	for stand: Node3D in _stands:
		_check(_roars[stand] == 1, "%s soltou roared %d vez(es)" % [stand.name, _roars[stand]])

	style.set(&"points", 0.0)
	deadline = Time.get_ticks_usec() + 500_000
	while _count(CHEER) > 0 and Time.get_ticks_usec() < deadline:
		await process_frame
	_check(_count(CHEER) == 0, "nota zerada: a torcida volta do CHEER")


func _check_writes() -> void:
	var before: Array[int] = []
	for stand: Node3D in _stands:
		before.append(int(stand.get(&"multimesh_writes")))
	await create_timer(1.0, true, false, true).timeout
	var written := 0
	for i: int in _stands.size():
		written += int(_stands[i].get(&"multimesh_writes")) - before[i]
	_check(written == 0, "parado e sem eventos, nada escrito no MultiMesh em 1 s (%d escritas)" % written)


# Herói parado logo à frente da fita por 8 s: quem está perto foge uma vez e espera,
# sem voltar e fugir de novo. Também é o controle positivo do contador de escritas.
func _check_personal_space(player: Node3D) -> void:
	var north := _stand("North")
	var count: int = north.call(&"figure_count")
	var writes_before := int(north.get(&"multimesh_writes"))
	player.global_position = north.to_global(Vector3(0.0, 0.05, 1.4))
	player.set(&"velocity", Vector3.ZERO)
	player.reset_physics_interpolation()
	var entries: Array[int] = []
	var was_fleeing: Array[bool] = []
	entries.resize(count)
	was_fleeing.resize(count)
	var deadline := Time.get_ticks_usec() + 8_000_000
	while Time.get_ticks_usec() < deadline:
		await process_frame
		for i: int in count:
			var fleeing := int(north.call(&"figure_state", i)) == FLEE
			if fleeing and not was_fleeing[i]:
				entries[i] += 1
			was_fleeing[i] = fleeing
	var scared := 0
	var worst := 0
	for i: int in count:
		scared += 1 if entries[i] > 0 else 0
		worst = maxi(worst, entries[i])
	_check(scared > 0, "herói parado na faixa espanta %d figurantes" % scared)
	_check(worst <= 1, "em 8 s parado na faixa, ninguém foge mais de uma vez (máximo %d)" % worst)
	_check(int(north.get(&"multimesh_writes")) > writes_before, "a fuga escreve no MultiMesh (o contador de escritas funciona)")
	player.global_position = Vector3(0.0, 0.05, 8.0)
	player.reset_physics_interpolation()


# Inimigo colado no público: quem está perto foge, como do herói.
func _check_enemy(player: Node3D, arena: Node) -> void:
	await _wait_calm(6.0)
	var north := _stand("North")
	var grunt := (load("res://scenes/enemies/enemy_grunt.tscn") as PackedScene).instantiate() as Node3D
	arena.add_child(grunt)
	grunt.global_position = north.to_global(Vector3(-8.0, 0.05, 0.9))
	grunt.reset_physics_interpolation()
	var near: Array[int] = []
	var space: float = north.get(&"personal_space")
	for i: int in int(north.call(&"figure_count")):
		if _flat(north.call(&"figure_position", i), grunt.global_position) < space * 0.8:
			near.append(i)
	var fled := false
	var deadline := Time.get_ticks_usec() + 600_000
	while not fled and Time.get_ticks_usec() < deadline:
		await process_frame
		for i: int in near:
			fled = fled or int(north.call(&"figure_state", i)) == FLEE
	_check(near.size() > 0 and fled, "inimigo colado na faixa espanta o público (%d perto)" % near.size())
	grunt.queue_free()


# Espera todos voltarem ao repouso (fotos, palmas, fugas acabadas).
func _wait_calm(limit: float) -> void:
	var deadline := Time.get_ticks_usec() + int(limit * 1_000_000.0)
	while Time.get_ticks_usec() < deadline:
		await process_frame
		if _count(IDLE) == _total():
			return
	_check(false, "o público voltou ao repouso em %.1f s (%d de %d)" % [limit, _count(IDLE), _total()])


func _all_cheering() -> bool:
	for stand: Node3D in _stands:
		for i: int in int(stand.call(&"figure_count")):
			var state := int(stand.call(&"figure_state", i))
			if state != CHEER and state != FLEE and state != RETURN:
				return false
	return true


func _count(state: int) -> int:
	var count := 0
	for stand: Node3D in _stands:
		for i: int in int(stand.call(&"figure_count")):
			if int(stand.call(&"figure_state", i)) == state:
				count += 1
	return count


func _total() -> int:
	var total := 0
	for stand: Node3D in _stands:
		total += int(stand.call(&"figure_count"))
	return total


func _stand(stand_name: String) -> Node3D:
	for stand: Node3D in _stands:
		if stand.name == stand_name:
			return stand
	return null


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
