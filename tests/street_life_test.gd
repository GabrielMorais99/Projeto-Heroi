extends SceneTree

# Tarefa 051: detalhes da rua. Letreiros de neon que engasgam (um quase queimado) e
# faixas de loja, cada um com material próprio; anúncios que trocam pela fila com
# troca de canal; bueiros com vapor; folhetos; papel picado no grito do público e a
# cada nota acima de S. Tudo dentro do StreetLife, sem mexer na cidade.

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const STREET_SCRIPT := "res://scripts/world/street_life.gd"
const STAND_SCRIPT := "res://scripts/world/crowd_stand.gd"
const STEAM_SHADER := "res://shaders/street_steam.gdshader"
const PAPER_SHADER := "res://shaders/street_paper.gdshader"
const TOON := preload("res://shaders/toon.gdshader")
const METAL := Color(0.13, 0.14, 0.19)
const MAX_NODES: int = 40
const WINDOW_USEC: int = 60_000_000
const STEP_USEC: int = 10_000
# Valores de StreetLife (o teste não usa o tipo: ver abaixo).
const DIM_GLOW: float = 0.22
const DIM_TEXT: float = 0.3
const TEXT_FIT := Vector2(0.86, 0.66)
const TUBE_SIGN_COUNT_MIN_LIT: float = 0.9

# Sem tipos StreetLife/CrowdStand/StyleRank aqui: o script de teste compila antes
# dos autoloads, e eles dependem do Trust (pelo PlayerController).
var _failed: bool = false
var _stands: Array[Node3D] = []
# O anúncio de cada painel logo depois do _ready (antes da primeira troca).
var _today: PackedStringArray = []


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste dos detalhes da rua excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var grunt_script: Script = load("res://scripts/enemies/enemy_grunt.gd")
	grunt_script.set(&"calm", true)
	# Fora da árvore: os sub-recursos da cena (materiais) são os mesmos objetos da
	# cidade do jogo, então dá para comparar com o que era antes do StreetLife.
	var fresh := (load(CITY_SCENE) as PackedScene).instantiate()
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var street := arena.get_node_or_null("StreetLife") as Node3D
	_check(street != null and street.get_script() != null
			and (street.get_script() as Script).resource_path == STREET_SCRIPT,
			"a Arena tem um StreetLife irmão do HeroCity")
	if street == null:
		quit(1)
		return
	var city := arena.get_node("HeroCity") as Node3D
	var crowd := arena.get_node_or_null("Crowd")
	if crowd != null:
		for node: Node in crowd.get_children():
			if node.get_script() != null and (node.get_script() as Script).resource_path == STAND_SCRIPT:
				_stands.append(node as Node3D)
	# A busca do público e da nota é adiada; a colisão entra depois de passos de física.
	for i: int in 4:
		await physics_frame
	await process_frame
	for i: int in int(street.call(&"ad_count")):
		_today.append(String(street.call(&"ad_text", i)))

	_check_neon(street, city, fresh)
	_check_pattern(street, city, fresh)
	await _check_ads(street, city, fresh)
	_check_vents(street)
	_check_leaflets(street)
	await _check_confetti(street)
	await _check_pause(street)
	_check_budget(street, city)

	fresh.free()
	grunt_script.set(&"calm", false)
	quit(1 if _failed else 0)


# --- neon ----------------------------------------------------------------------------

func _check_neon(street: Node3D, city: Node3D, fresh: Node) -> void:
	var count: int = street.call(&"flicker_count")
	var wanted: int = street.get(&"flicker_signs")
	var radius: float = street.get(&"sign_radius")
	_check(count == wanted, "%d letreiros piscam (flicker_signs = %d)" % [count, wanted])
	var dying: int = street.call(&"dying_index")
	_check(dying >= 0 and dying < count, "um deles é o quase queimado (nº %d)" % dying)

	var listed: Dictionary[Node, bool] = {}
	var own: Dictionary[Material, bool] = {}
	var far := ""
	var shared := ""
	for i: int in count:
		var node: Node3D = street.call(&"tube_node", i)
		listed[node] = true
		var distance := Vector2(node.global_position.x - city.global_position.x,
				node.global_position.z - city.global_position.z).length()
		if not String(node.name).begins_with("BladeSign") or distance > radius:
			far = "%s a %.1f m" % [node.name, distance]
		var material: ShaderMaterial = street.call(&"tube_material", i)
		own[material] = true
		for glow: Node in _glows(node):
			var original := fresh.get_node(city.get_path_to(glow)) as MeshInstance3D
			if (glow as MeshInstance3D).material_override != material or original.material_override == material:
				shared = "%s/%s" % [node.name, glow.name]
	_check(far.is_empty(), "todos são BladeSign a até %.0f m do centro da praça %s" % [radius, far])
	_check(shared.is_empty(), "cada letreiro tem material próprio, nos dois Glow, diferente do da cidade %s" % shared)

	var bands: int = street.call(&"band_count")
	_check(bands >= 2 and bands <= 3, "%d faixas de loja piscam (2 ou 3)" % bands)
	var band_ok := true
	for k: int in bands:
		var band: MeshInstance3D = street.call(&"tube_node", count + k)
		listed[band] = true
		var material: ShaderMaterial = street.call(&"tube_material", count + k)
		own[material] = true
		var original := fresh.get_node(city.get_path_to(band)) as MeshInstance3D
		band_ok = band_ok and String(band.name).begins_with("ShopBand") and band.material_override == material \
				and original.material_override != material
	_check(band_ok, "cada faixa de loja tem material próprio")

	# Fora da lista: ninguém usa um material próprio, e o Glow segue com o compartilhado.
	var leaked := 0
	var kept := 0
	var changed := 0
	for node: Node in city.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var name := String(mesh.name)
		var is_glow := name.begins_with("Glow")
		if not is_glow and not name.begins_with("ShopBand"):
			continue
		if listed.has(mesh) or listed.has(mesh.get_parent()):
			continue
		if own.has(mesh.material_override):
			leaked += 1
		if is_glow:
			var original := fresh.get_node(city.get_path_to(mesh)) as MeshInstance3D
			if mesh.material_override == original.material_override:
				kept += 1
			else:
				changed += 1
	_check(leaked == 0, "nenhum Glow ou faixa fora da lista usa um material próprio (%d)" % leaked)
	_check(kept > 0 and changed == 0, "os %d Glow que não piscam seguem com o material compartilhado original (%d trocados)" % [kept, changed])


func _check_pattern(street: Node3D, city: Node3D, fresh: Node) -> void:
	var count: int = street.call(&"flicker_count")
	var bands: int = street.call(&"band_count")
	var dying: int = street.call(&"dying_index")
	var start := 987_654_321_000
	var lit_share: Array[float] = []
	var first_off := PackedInt64Array()
	var first_on := PackedInt64Array()
	var pure := true
	for i: int in count + bands:
		var lit := 0
		var off_at := -1
		var on_at := -1
		var samples := WINDOW_USEC / STEP_USEC
		for s: int in samples:
			var t := start + s * STEP_USEC
			if street.call(&"sign_lit_at", i, t):
				lit += 1
				if off_at >= 0 and on_at < 0:
					on_at = t
			elif off_at < 0:
				off_at = t
		lit_share.append(float(lit) / samples)
		first_off.append(off_at)
		first_on.append(on_at)
		var forward: Array[bool] = []
		for k: int in 400:
			forward.append(street.call(&"sign_lit_at", i, start + k * 37_000))
		for k: int in range(399, -1, -1):
			pure = pure and bool(street.call(&"sign_lit_at", i, start + k * 37_000)) == forward[k]
	_check(pure, "sign_lit_at é determinístico (mesma resposta consultando o tempo de trás para a frente)")

	var least_regular := 1.0
	var all_off := true
	for i: int in count:
		all_off = all_off and first_off[i] >= 0
		if i != dying:
			least_regular = minf(least_regular, lit_share[i])
	var shares := PackedStringArray()
	for share: float in lit_share:
		shares.append("%.1f%%" % (share * 100.0))
	print("   aceso em 60 s: %s (quase queimado: nº %d)" % [", ".join(shares), dying])
	_check(all_off, "em 60 s, cada letreiro apaga ao menos uma vez")
	_check(least_regular >= TUBE_SIGN_COUNT_MIN_LIT, "os letreiros comuns ficam acesos ≥ 90%% do tempo (menor %.1f%%)" % (least_regular * 100.0))
	if dying >= 0:
		_check(lit_share[dying] < least_regular and lit_share[dying] >= 0.75,
				"o quase queimado fica aceso menos que os outros (%.1f%%), mas ainda a maior parte do tempo" % (lit_share[dying] * 100.0))
	var bands_ok := true
	for k: int in bands:
		bands_ok = bands_ok and first_off[count + k] >= 0 and lit_share[count + k] >= 0.95
	_check(bands_ok, "as faixas de loja também engasgam, mais raro (acesas ≥ 95%)")

	# Apagado e aceso no material: × 0,22 no tubo e × 0,3 no texto; aceso, exatamente
	# a cor original da cidade.
	var exact := true
	var dimmed := true
	var detail := ""
	for i: int in count + bands:
		if first_off[i] < 0 or first_on[i] < 0:
			exact = false
			continue
		var node: Node3D = street.call(&"tube_node", i)
		var material: ShaderMaterial = street.call(&"tube_material", i)
		var source := fresh.get_node(city.get_path_to(_glows(node)[0] if i < count else node)) as MeshInstance3D
		var original: Color = (source.material_override as ShaderMaterial).get_shader_parameter(&"albedo")
		street.call(&"refresh_tubes", first_off[i])
		var off_color: Color = material.get_shader_parameter(&"albedo")
		dimmed = dimmed and not street.call(&"is_lit", i) \
				and off_color.is_equal_approx(Color(original.r * DIM_GLOW, original.g * DIM_GLOW, original.b * DIM_GLOW, original.a))
		for label: Node in _texts(node):
			var text_original := (fresh.get_node(city.get_path_to(label)) as Label3D).modulate
			var dim := Color(text_original.r * DIM_TEXT, text_original.g * DIM_TEXT, text_original.b * DIM_TEXT, text_original.a)
			dimmed = dimmed and (label as Label3D).modulate.is_equal_approx(dim)
		street.call(&"refresh_tubes", first_on[i])
		var on_color: Color = material.get_shader_parameter(&"albedo")
		if not street.call(&"is_lit", i) or on_color != original:
			exact = false
			detail = "nº %d: %s, original %s" % [i, on_color, original]
		for label: Node in _texts(node):
			exact = exact and (label as Label3D).modulate == (fresh.get_node(city.get_path_to(label)) as Label3D).modulate
	_check(dimmed, "apagado: albedo × 0,22 e texto × 0,3 (o tubo frio ainda aparece)")
	_check(exact, "aceso, a cor do material e do texto volta a ser exatamente a original %s" % detail)


# --- anúncios --------------------------------------------------------------------------

func _check_ads(street: Node3D, city: Node3D, fresh: Node) -> void:
	var count: int = street.call(&"ad_count")
	var queue: int = street.call(&"ad_queue_size")
	_check(count == 4, "%d painéis de anúncio" % count)
	_check(queue == count + 7, "a fila tem os %d anúncios de hoje e os 7 novos (%d)" % [count, queue])
	var live := city.get_node("PlazaWest/Screens/LiveScreen/Feed/Screen") as MeshInstance3D
	var board := city.get_node("PlazaNorth/Screens/RankingBoard/Screen") as MeshInstance3D
	var live_material := live.material_override
	var board_material := board.material_override
	var fresh_board := fresh.get_node("PlazaNorth/Screens/RankingBoard/Screen") as MeshInstance3D
	_check(board_material == fresh_board.material_override, "o RankingBoard segue com o material da cidade")

	var paths := PackedStringArray()
	var own_ok := true
	var today_ok := true
	var materials: Dictionary[Material, bool] = {}
	for i: int in count:
		var panel: Node3D = street.call(&"ad_node", i)
		var path := String(city.get_path_to(panel))
		paths.append(path)
		var screen := panel.get_node("Screen") as MeshInstance3D
		var original := fresh.get_node(path + "/Screen") as MeshInstance3D
		own_ok = own_ok and screen.material_override != original.material_override \
				and not materials.has(screen.material_override)
		materials[screen.material_override] = true
		today_ok = today_ok and i < _today.size() and _today[i] == (fresh.get_node(path + "/Text") as Label3D).text
	var only_ads := true
	for path: String in paths:
		only_ads = only_ads and path.begins_with("Plaza") and path.get_file().begins_with("Ad") \
				and path.get_base_dir().ends_with("/Screens")
	_check(only_ads, "os painéis são os Ad* de Plaza*/Screens: %s" % ", ".join(paths))
	_check(own_ok, "cada painel tem a sua cópia do material da tela")
	_check(today_ok, "cada painel começa com o próprio anúncio de hoje")

	# Troca de canal em tempo real: o primeiro painel troca em ad_every / 4.
	var first: Node3D = street.call(&"ad_node", 0)
	var label := first.get_node("Text") as Label3D
	var material := (first.get_node("Screen") as MeshInstance3D).material_override as ShaderMaterial
	var before := String(street.call(&"ad_text", 0))
	var hidden_from := -1
	var hidden_for := -1
	var light_screen := false
	var deadline := Time.get_ticks_usec() + int((float(street.get(&"ad_every")) + 1.0) * 1_000_000.0)
	while Time.get_ticks_usec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		if not label.visible:
			if hidden_from < 0:
				hidden_from = now
			var top: Color = material.get_shader_parameter(&"color_top")
			var bottom: Color = material.get_shader_parameter(&"color_bottom")
			light_screen = top.get_luminance() > 0.6 and bottom.get_luminance() > 0.45
		elif hidden_from >= 0:
			hidden_for = now - hidden_from
			break
	_check(hidden_from >= 0 and light_screen, "troca de canal: texto escondido e tela clara")
	_check(hidden_for >= 100_000 and hidden_for <= 230_000, "a troca de canal dura %.0f ms (0,12 a 0,18 s)" % (hidden_for / 1000.0))
	_check(String(street.call(&"ad_text", 0)) != before and label.text == String(street.call(&"ad_text", 0)),
			"depois vem o próximo anúncio (\"%s\")" % String(street.call(&"ad_text", 0)).replace("\n", " / "))

	# Uma volta inteira da fila em cada painel, forçando as trocas.
	var round_ok := true
	var fit_ok := true
	var same_as_city := true
	var city_detail := ""
	var colors_ok := true
	var worst := 0.0
	for i: int in count:
		var panel: Node3D = street.call(&"ad_node", i)
		var screen := panel.get_node("Screen") as MeshInstance3D
		var text_node := panel.get_node("Text") as Label3D
		var box := Vector2(screen.get_aabb().size.x * screen.scale.x, screen.get_aabb().size.y * screen.scale.y) * TEXT_FIT
		var seen: Dictionary[String, bool] = {}
		var city_label := fresh.get_node(String(city.get_path_to(panel)) + "/Text") as Label3D
		var start := String(street.call(&"ad_text", i))
		var last_top: Color = (screen.material_override as ShaderMaterial).get_shader_parameter(&"color_top")
		for step: int in queue:
			street.call(&"advance_ad", i)
			var text := String(street.call(&"ad_text", i))
			if step < queue - 1:
				round_ok = round_ok and not seen.has(text) and text != start
			else:
				round_ok = round_ok and text == start and seen.size() == queue - 1
			seen[text] = true
			round_ok = round_ok and text_node.text == text and text_node.visible
			var font := text_node.font if text_node.font != null else ThemeDB.fallback_font
			var measured := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, text_node.font_size) \
					* text_node.pixel_size
			worst = maxf(worst, maxf(measured.x / box.x, measured.y / box.y))
			fit_ok = fit_ok and measured.x <= box.x * 1.01 and measured.y <= box.y * 1.01
			if text == city_label.text:
				var gap := absf(text_node.pixel_size - city_label.pixel_size) / city_label.pixel_size
				if gap > 0.005:
					same_as_city = false
					city_detail = "%s: %.5f em vez de %.5f" % [panel.name, text_node.pixel_size, city_label.pixel_size]
			var top: Color = (screen.material_override as ShaderMaterial).get_shader_parameter(&"color_top")
			colors_ok = colors_ok and top != last_top
			last_top = top
	_check(round_ok, "em uma volta inteira da fila (%d), nenhum painel repete anúncio antes de passar por todos" % queue)
	_check(fit_ok, "o texto cabe na caixa da tela (maior ocupação %.1f%% da caixa)" % (worst * 100.0))
	_check(same_as_city, "no anúncio de hoje, o tamanho do texto é o mesmo que o gerador da cidade gravou %s" % city_detail)
	_check(colors_ok, "cada anúncio troca as cores da tela")
	var distinct: Dictionary[String, bool] = {}
	for i: int in count:
		distinct[String(street.call(&"ad_text", i))] = true
	_check(distinct.size() == count, "os painéis não mostram o mesmo anúncio ao mesmo tempo")
	_check(live.material_override == live_material and board.material_override == board_material,
			"o material da tela do LiveScreen e o do RankingBoard continuam os mesmos objetos")


# --- vapor e folhetos ----------------------------------------------------------------------

func _check_vents(street: Node3D) -> void:
	var count: int = street.call(&"vent_count")
	var wanted: Array = street.get(&"vents")
	_check(count == 4 and wanted.size() == 4, "4 bueiros (%d)" % count)
	var grate_ok := true
	var steam_ok := true
	var floor_ok := true
	var closest := INF
	var space := street.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	var solid := ""
	for i: int in count:
		var grate: MeshInstance3D = street.call(&"vent_node", i)
		var mesh := grate.mesh as BoxMesh
		var toon := grate.material_override as ShaderMaterial
		grate_ok = grate_ok and mesh != null and is_equal_approx(mesh.size.x, 1.0) and is_equal_approx(mesh.size.z, 0.6) \
				and toon != null and toon.shader == TOON and toon.get_shader_parameter(&"scenery") \
				and (toon.get_shader_parameter(&"albedo") as Color).is_equal_approx(METAL) \
				and grate.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF \
				and grate.find_children("*", "CollisionObject3D", true, false).is_empty()
		var top := grate.global_position.y + mesh.size.y * 0.5 if mesh != null else INF
		floor_ok = floor_ok and top < 0.1 and grate.global_position.y > -0.01
		var steam := grate.get_node_or_null("Steam") as GPUParticles3D
		var steam_material := steam.material_override as ShaderMaterial if steam else null
		steam_ok = steam_ok and steam != null and steam.emitting and not steam.one_shot \
				and steam_material != null and steam_material.shader.resource_path == STEAM_SHADER \
				and steam.amount <= 20 and roundi(steam.amount * steam.amount_ratio) >= 12 \
				and steam.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for stand: Node3D in _stands:
			for k: int in int(stand.call(&"figure_count")):
				var home: Vector3 = stand.call(&"home_position", k)
				closest = minf(closest, Vector2(home.x - grate.global_position.x, home.z - grate.global_position.z).length())
		# Sem sólido em cima da grade nem na coluna de vapor logo acima.
		shape.size = Vector3(1.0, 2.0, 0.6)
		query.shape = shape
		query.transform = Transform3D(grate.global_basis, grate.global_position + Vector3(0.0, 1.1, 0.0))
		var hits := space.intersect_shape(query, 1)
		if not hits.is_empty():
			solid = "bueiro %d em %s" % [i + 1, (hits[0].collider as Node).name]
	_check(grate_ok, "cada bueiro é uma grade de 1,0 × 0,6 m no toon de cenário cor de metal, sem colisão nem sombra")
	_check(floor_ok, "as grades ficam no chão (y < 0,1)")
	_check(steam_ok, "cada bueiro solta vapor: um GPUParticles3D emitindo, de 12 a 20 baforadas, no street_steam")
	_check(closest >= 1.5, "nenhum bueiro a menos de 1,5 m de um figurante (mais perto %.2f m)" % closest)
	_check(solid.is_empty(), "nenhum sólido em cima dos bueiros %s" % solid)


func _check_leaflets(street: Node3D) -> void:
	var leaflets: GPUParticles3D = street.call(&"leaflet_emitter")
	var material := leaflets.material_override as ShaderMaterial if leaflets else null
	var process := leaflets.process_material as ParticleProcessMaterial if leaflets else null
	_check(leaflets != null and leaflets.emitting and not leaflets.one_shot and leaflets.amount <= 14,
			"folhetos: um GPUParticles3D emitindo, com no máximo 14 (%d)" % (leaflets.amount if leaflets else -1))
	_check(material != null and material.shader.resource_path == PAPER_SHADER and int(material.get_shader_parameter(&"kind")) == 0
			and (leaflets.draw_pass_1 as QuadMesh).size.is_equal_approx(Vector2(0.21, 0.30)),
			"o folheto é um quad de 0,21 × 0,30 m no street_paper (kind 0)")
	if process != null:
		var low := leaflets.global_position.y - process.emission_box_extents.y
		var high := leaflets.global_position.y + process.emission_box_extents.y
		var shortest := leaflets.lifetime * (1.0 - process.lifetime_randomness)
		_check(absf(low - 1.5) < 0.05 and absf(high - 6.5) < 0.05 and process.emission_box_extents.x >= 25.0,
				"emissão sobre a praça, entre %.2f e %.2f m de altura" % [low, high])
		_check(is_equal_approx(process.flatness, 1.0) and process.direction.y > -0.1,
				"folhetos sem espalhamento vertical e descendo devagar: quase nenhum chega ao chão")
		_check(shortest >= 10.0 - 0.01 and leaflets.lifetime <= 14.0, "vida de %.1f a %.1f s" % [shortest, leaflets.lifetime])


# --- papel picado ----------------------------------------------------------------------------

func _check_confetti(street: Node3D) -> void:
	var rain: Array = street.call(&"rain_emitters")
	_check(rain.size() >= 2, "a chuva tem %d emissores em rodízio" % rain.size())
	var shapes_ok := true
	for emitter: GPUParticles3D in rain:
		var material := emitter.material_override as ShaderMaterial
		var box := (emitter.process_material as ParticleProcessMaterial).emission_box_extents
		shapes_ok = shapes_ok and emitter.one_shot and material.shader.resource_path == PAPER_SHADER \
				and int(material.get_shader_parameter(&"kind")) == 1 \
				and (emitter.draw_pass_1 as QuadMesh).size.is_equal_approx(Vector2(0.06, 0.10)) \
				and box.x >= 20.0 and box.z >= 15.0 and absf(emitter.global_position.y - 14.0) < 0.5
	_check(shapes_ok, "chuva: one_shot, caixa de ~50 × 40 m a 14 m, papel de 0,06 × 0,10 m no street_paper (kind 1)")
	_check(_stands.size() == 3, "a Arena tem 3 trechos de público (%d)" % _stands.size())
	if _stands.size() != 3:
		return
	var cannons_ok := true
	for stand: Node3D in _stands:
		var cannons: Array = street.call(&"cannons_of", stand)
		cannons_ok = cannons_ok and not cannons.is_empty()
		for cannon: GPUParticles3D in cannons:
			cannons_ok = cannons_ok and cannon.one_shot and cannon.amount >= 40 and cannon.is_inside_tree() \
					and street.is_ancestor_of(cannon)
	_check(cannons_ok, "cada trecho do público tem canhões de confete (one_shot, ~60 papéis)")

	_check(int(street.get(&"bursts")) == 0 and _emitting(rain) == 0 and _emitting_cannons(street) == 0,
			"parado no começo: nenhuma rajada e nada emitindo")

	# O grito de um trecho: o canhão dele e a chuva. Os outros dois gritam no mesmo
	# quadro e só disparam o próprio canhão.
	var north := _stands[0]
	north.emit_signal(&"roared")
	_check(int(street.get(&"bursts")) == 1 and _emitting(rain) == 1,
			"roared no trecho %s: bursts = 1 e a chuva disparada" % north.name)
	var first := _first_emitting(rain)
	var first_ratio := first.amount_ratio if first else 0.0
	_check(_emitting(street.call(&"cannons_of", north)) == 1 and _emitting_cannons(street) == 1,
			"o canhão do trecho que gritou dispara, só ele")
	for k: int in range(1, _stands.size()):
		_stands[k].emit_signal(&"roared")
	_check(int(street.get(&"bursts")) == 1 and _emitting(rain) == 1,
			"os outros trechos gritando no mesmo quadro não repetem a chuva (bursts = %d)" % int(street.get(&"bursts")))
	_check(_emitting_cannons(street) == _stands.size(), "cada trecho dispara o próprio canhão")
	_check(first_ratio >= 0.55 and roundi(first.amount * first_ratio) >= 350,
			"nota S: ~%d papéis na chuva" % roundi(first.amount * first_ratio))

	await create_timer(0.7, true, false, true).timeout
	# A nota caiu e voltou a S logo depois: o público grita de novo, sem outra chuva.
	north.emit_signal(&"roared")
	_check(int(street.get(&"bursts")) == 1, "grito de novo 0,7 s depois (nota oscilando em S): sem outra chuva")
	var found := root.find_children("*", "StyleRank", true, false)
	_check(not found.is_empty(), "a Arena tem um StyleRank")
	if found.is_empty():
		return
	var style := found[0]
	var per_rank: float = style.get(&"points_per_rank")
	style.call(&"add", per_rank * 5.8)
	_check(int(style.call(&"rank")) == 6, "nota forçada para SS (índice %d)" % int(style.call(&"rank")))
	await _wait_bursts(street, 2)
	var second := _newest(rain, first)
	_check(int(street.get(&"bursts")) == 2 and second != null and first.emitting,
			"SS: mais uma rajada, num emissor livre, sem cortar a primeira (bursts = %d)" % int(street.get(&"bursts")))
	_check(second != null and second.amount_ratio > first_ratio,
			"a rajada de SS é maior (amount_ratio %.2f > %.2f)" % [second.amount_ratio if second else 0.0, first_ratio])
	await create_timer(0.3, true, false, true).timeout
	_check(int(street.get(&"bursts")) == 2, "o grito do público na subida a SS não repete a chuva")

	style.call(&"add", per_rank)
	_check(int(style.call(&"rank")) == 7, "nota forçada para SSS")
	await _wait_bursts(street, 3)
	var third := _newest(rain, null)
	_check(int(street.get(&"bursts")) == 3 and third != null and second != null and third.amount_ratio > second.amount_ratio,
			"SSS: outra rajada, maior ainda (amount_ratio %.2f)" % (third.amount_ratio if third else 0.0))
	await create_timer(0.6, true, false, true).timeout
	_check(int(street.get(&"bursts")) == 3, "nota parada em SSS: nenhuma rajada a mais")
	var used: Dictionary[GPUParticles3D, bool] = {first: true, second: true, third: true}
	_check(used.size() == 3, "as três rajadas usaram os três emissores, sem reaproveitar um com papel no ar")
	street.call(&"_celebrate", 7, false)
	_check(int(street.get(&"bursts")) == 3, "com os três emissores ainda com papel no ar, uma rajada a mais é ignorada")
	style.set(&"points", 0.0)


# Pausa: o relógio do StreetLife não anda (o neon, os anúncios e os bueiros seguem
# de onde pararam, em vez de trocarem todos juntos ao despausar).
func _check_pause(street: Node3D) -> void:
	var clock_before: int = street.call(&"_now_usec")
	paused = true
	await create_timer(0.6, true, false, true).timeout
	paused = false
	await process_frame
	var clock_after: int = street.call(&"_now_usec")
	_check(clock_after - clock_before < 200_000,
			"0,6 s de pausa: o relógio da rua andou só %.0f ms" % ((clock_after - clock_before) / 1000.0))


func _wait_bursts(street: Node3D, wanted: int) -> void:
	var deadline := Time.get_ticks_usec() + 1_000_000
	while int(street.get(&"bursts")) < wanted and Time.get_ticks_usec() < deadline:
		await process_frame


func _emitting(pool: Array) -> int:
	var count := 0
	for emitter: GPUParticles3D in pool:
		if emitter.emitting:
			count += 1
	return count


func _emitting_cannons(street: Node3D) -> int:
	var count := 0
	for stand: Node3D in _stands:
		count += _emitting(street.call(&"cannons_of", stand))
	return count


func _first_emitting(pool: Array) -> GPUParticles3D:
	for emitter: GPUParticles3D in pool:
		if emitter.emitting:
			return emitter
	return null


# O emissor disparado por último: o de amount_ratio ainda não visto (ou o maior).
func _newest(pool: Array, besides: GPUParticles3D) -> GPUParticles3D:
	var best: GPUParticles3D = null
	for emitter: GPUParticles3D in pool:
		if emitter == besides or not emitter.emitting:
			continue
		if best == null or emitter.amount_ratio > best.amount_ratio:
			best = emitter
	return best


# --- orçamento -------------------------------------------------------------------------------

func _check_budget(street: Node3D, city: Node3D) -> void:
	var nodes := street.find_children("*", "", true, false).size() + 1
	_check(nodes <= MAX_NODES, "o StreetLife adiciona %d nós (no máximo %d)" % [nodes, MAX_NODES])
	_check(city.find_children("*", "GPUParticles3D", true, false).is_empty()
			and city.find_children("Vent*", "", true, false).is_empty(),
			"nada foi criado dentro do HeroCity")


func _glows(node: Node) -> Array[Node]:
	var glows: Array[Node] = []
	for child: Node in node.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Glow"):
			glows.append(child)
	return glows


func _texts(node: Node) -> Array[Node]:
	var texts: Array[Node] = []
	for child: Node in node.get_children():
		if child is Label3D and String(child.name).begins_with("Text"):
			texts.append(child)
	return texts
