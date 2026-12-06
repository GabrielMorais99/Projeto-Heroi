extends SceneTree

# Tarefa 048: o telão "AO VIVO" da praça oeste transmite a luta pela câmera de um
# drone, com tarja do herói e mini placar, e só renderiza quando vale a pena.

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const SHADER := "res://shaders/live_screen.gdshader"
# Nós da cidade fora do LiveScreen: os 6239 de antes (graffiti_test, sem Tear e
# Graffiti) menos os 6 do anúncio trocado (Ad, Frame, 2 Bracket, Screen e Text).
const NODES_BEFORE_WITHOUT_AD: int = 6233

# Sem tipo LiveScreen aqui: o script de teste compila antes dos autoloads, e o
# LiveScreen usa o Trust.
var _failed: bool = false


func _initialize() -> void:
	create_timer(40.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	Engine.time_scale = 1.0
	_check(false, "o teste do telão ao vivo excedeu 40 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	_check_city()
	await _check_running()
	quit(1 if _failed else 0)


func _check_city() -> void:
	var city := (load(CITY_SCENE) as PackedScene).instantiate()
	# Contado antes de entrar na árvore: o LiveScreen e os pegáveis criam filhos no _ready.
	var others := 0
	var old_ads := 0
	var stack: Array[Node] = [city]
	while stack.size() > 0:
		var node: Node = stack.pop_back()
		var name := String(node.name)
		if node is Label3D and (node as Label3D).text == "AO VIVO\nPRAÇA DO ÍNDICE":
			old_ads += 1
		if not name.begins_with("LiveScreen") and not name.begins_with("Tear") \
				and not name.begins_with("Graffiti") and not _inside_live_screen(node):
			others += 1
		stack.append_array(node.get_children())
	var screens := city.get_node_or_null("PlazaWest/Screens")
	var live := screens.get_node_or_null("LiveScreen") if screens else null
	var feed := live.get_node_or_null("Feed") if live else null
	_check(feed != null and feed.get_script() != null
			and (feed.get_script() as Script).resource_path == "res://scripts/world/live_screen.gd",
			"a praça oeste tem um LiveScreen com Feed")
	_check(feed != null and feed.get(&"size") == Vector2(12.0, 5.0), "o Feed tem 12 × 5 m")
	_check(old_ads == 0, "não sobrou o anúncio \"AO VIVO / PRAÇA DO ÍNDICE\"")
	_check(others == NODES_BEFORE_WITHOUT_AD,
			"o resto da cidade não mudou (%d nós, esperado %d)" % [others, NODES_BEFORE_WITHOUT_AD])
	city.free()


func _inside_live_screen(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null:
		if String(parent.name).begins_with("LiveScreen"):
			return true
		parent = parent.get_parent()
	return false


func _check_running() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var feed := arena.get_node("HeroCity/PlazaWest/Screens/LiveScreen/Feed") as Node3D
	var viewport := feed.get_node_or_null("Viewport") as SubViewport
	var camera := viewport.get_node_or_null("Camera") as Camera3D if viewport else null
	var screen := feed.get_node_or_null("Screen") as MeshInstance3D
	var layer_bit: int = 1 << (int(feed.get(&"screen_layer")) - 1)
	_check(viewport != null and viewport.size == feed.get(&"resolution")
			and viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
			"SubViewport do tamanho da resolução, sem atualizar sempre")
	_check(screen != null and screen.layers == layer_bit, "o quad Screen está só na camada do telão")
	_check(camera != null and camera.cull_mask & layer_bit == 0, "a câmera da transmissão não vê o telão")
	var material := screen.material_override as ShaderMaterial if screen else null
	_check(material != null and material.shader.resource_path == SHADER
			and material.get_shader_parameter(&"feed") is ViewportTexture,
			"o quad usa o live_screen.gdshader com a ViewportTexture")

	await create_timer(1.2, false, true).timeout
	# Tempo do jogo parado: os drones param no ar, e a câmera (copiada no _process, em
	# tempo real) alcança a lente no quadro seguinte.
	Engine.time_scale = 0.0
	await process_frame
	await process_frame
	var best := INF
	var matched := false
	for node: Node in arena.find_children("*", "Node3D", true, false):
		if node is CameraDrone:
			var lens: Transform3D = (node as CameraDrone).lens_transform()
			var error := lens.origin.distance_to(camera.global_position) \
					+ (lens.basis.x - camera.global_basis.x).length() \
					+ (lens.basis.z - camera.global_basis.z).length()
			best = minf(best, error)
			# 1 cm: a lente é interpolada, e a fração de interpolação anda entre o
			# _process que copiou a câmera e esta conta. Drones distam metros entre si.
			matched = matched or error < 0.01
	_check(matched, "a câmera da transmissão está na lente de um drone (erro %.4f)" % best)

	# Ainda com o tempo parado (o enxame não mexe na visibilidade): o drone ativo some
	# e o telão corta já para outro à vista; com todos escondidos, segura o quadro.
	var drones: Array[CameraDrone] = []
	for node: Node in arena.find_children("*", "Node3D", true, false):
		if node is CameraDrone:
			drones.append(node)
	var active := feed.get("_active") as CameraDrone
	active.visible = false
	await process_frame
	var switched := feed.get("_active") as CameraDrone
	_check(switched != null and switched != active and switched.visible,
			"drone ativo sumiu: corta na hora para outro à vista")
	for drone: CameraDrone in drones:
		drone.visible = false
	await process_frame
	var held := camera.global_transform
	await process_frame
	await process_frame
	_check(camera.global_transform.is_equal_approx(held) and feed.get("_active") == switched,
			"sem drone à vista, o telão segura o último quadro (sem plano fixo)")
	for drone: CameraDrone in drones:
		drone.visible = true
	Engine.time_scale = 1.0

	var ranking: HeroRanking = feed.get(&"ranking")
	var lower := (feed.get("_lower") as Label).text
	_check(lower.contains("Nº 1") and lower.contains(ranking.player_name), "a tarja mostra \"%s\"" % lower)
	var board: Array = feed.get("_board")
	var filled := board.filter(func(label: Label) -> bool: return not label.text.is_empty())
	_check(board.size() == 3 and filled.size() == 3, "o mini placar tem 3 linhas")

	# A conta do "vale renderizar?": sem tela o notificador nunca liga, então o teste
	# passa `on_screen` direto.
	var probe := Camera3D.new()
	arena.add_child(probe)
	var normal := screen.global_basis.z
	probe.global_position = screen.global_position + normal * 20.0
	_check(feed.call(&"wants_render", true, probe), "de frente a 20 m, renderiza")
	_check(not feed.call(&"wants_render", false, probe), "fora da tela, não renderiza")
	probe.global_position = screen.global_position + normal * 300.0
	_check(not feed.call(&"wants_render", true, probe), "a 300 m, não renderiza")
	probe.global_position = screen.global_position - normal * 20.0
	_check(not feed.call(&"wants_render", true, probe), "por trás do telão, não renderiza")
	var dimension := root.get_node("Dimension")
	var old_style: Variant = dimension.get("current_style")
	var paper := RealityStyle.new()
	paper.silhouette_mode = true
	dimension.set("current_style", paper)
	probe.global_position = screen.global_position + normal * 20.0
	_check(not feed.call(&"wants_render", true, probe), "na Silhueta (telão de papel), não renderiza")
	dimension.set("current_style", old_style)

	# Câmera do jogo a 300 m: nenhuma imagem nova por 1 s.
	var far := Camera3D.new()
	arena.add_child(far)
	far.global_position = feed.global_position + Vector3(300.0, 0.0, 0.0)
	far.look_at(feed.global_position)
	far.current = true
	await process_frame
	var before: int = feed.get(&"renders")
	# Segundo de relógio: o hitstop desacelera o jogo, não a TV.
	await create_timer(1.0, true, false, true).timeout
	_check(int(feed.get(&"renders")) == before, "com a câmera a 300 m, o telão não renderiza")

	if DisplayServer.get_name() != "headless":
		# Com tela: de frente e perto, ele renderiza até `fps` vezes por segundo.
		far.global_position = feed.global_position + feed.global_basis.z * 20.0
		far.look_at(feed.global_position)
		before = feed.get(&"renders")
		await create_timer(1.0, true, false, true).timeout
		var made: int = int(feed.get(&"renders")) - before
		_check(made > 5 and made <= int(feed.get(&"fps")) + 2, "de perto, %d imagens em 1 s" % made)
	arena.free()
