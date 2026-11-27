extends Node

# Player e inimigos registram seus sinais no _ready, inclusive a cada respawn de inimigo.
# O Estalo tem um sinal próprio para distinguir trocas jogáveis de trocas forçadas.
signal trust_changed(value: float, delta: float, reason: StringName)
signal tier_changed(tier: int)

var rules: TrustRules = preload("res://data/world/default_trust_rules.tres")
var value: float

var _player: PlayerController
var _previous_health: float
var _recent_hits: Array[StringName] = []
var _idle_left: float


func _ready() -> void:
	value = clampf(rules.start_value, rules.min_value, rules.max_value)
	_idle_left = rules.idle_delay
	Dimension.shift_performed.connect(_on_shift_performed)
	Dimension.style_changed.connect(_on_style_changed)


func watch_player(player: PlayerController) -> void:
	_player = player
	_previous_health = player.health.current
	player.attack_hit.connect(_on_attack_hit)
	player.health.changed.connect(_on_player_health_changed)


func watch_enemy(defeated: Signal) -> void:
	var enemy := defeated.get_object() as Node
	defeated.connect(_on_enemy_defeated.bind(enemy.is_in_group(&"boss")))


func add(amount: float, reason: StringName) -> void:
	var previous := value
	var previous_tier := get_tier()
	# Perdas não derrubam a Confiança abaixo do piso; ganhos seguem até o teto.
	var floor_value := minf(previous, rules.min_value) if amount < 0.0 else 0.0
	value = clampf(value + amount, floor_value, rules.max_value)
	if value == previous:
		return
	var tier := get_tier()
	if tier != previous_tier:
		tier_changed.emit(tier)
	trust_changed.emit(value, value - previous, reason)


func get_tier() -> int:
	for tier: int in range(rules.tier_thresholds.size() - 1, 0, -1):
		if value >= rules.tier_thresholds[tier]:
			return tier
	return 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or delta <= 0.0:
		return
	_idle_left -= delta
	if _idle_left > 0.0:
		return
	var ticks := floori(-_idle_left) + 1
	_idle_left += ticks
	if value > rules.idle_floor:
		var loss := minf(ticks * rules.idle_decay_per_second, value - rules.idle_floor)
		add(-loss, &"idle")


func _on_attack_hit(attack: AttackData, _target: Hurtbox) -> void:
	_idle_left = rules.idle_delay
	var repeated := _recent_hits.has(attack.id)
	_recent_hits.append(attack.id)
	while _recent_hits.size() > rules.recent_hit_count:
		_recent_hits.pop_front()
	if repeated:
		add(-rules.repeat_penalty, &"repeat")
	else:
		add(rules.variety_bonus, &"variety")
	if _player.combo_count % rules.combo_step == 0:
		add(rules.combo_bonus, &"combo")


func _on_shift_performed() -> void:
	if not is_instance_valid(_player):
		return
	if _player.current_attack_has_hit:
		add(rules.dimension_cancel_bonus, &"dimension_cancel")
	elif _player.combo_count == 0:
		add(-rules.shift_cost_idle, &"idle_shift")


func _on_style_changed(_style: RealityStyle) -> void:
	if is_instance_valid(_player) and _player.combo_count >= rules.style_min_combo:
		add(rules.style_bonus, &"style")


func _on_player_health_changed(current: float, _max_health: float) -> void:
	var damage := _previous_health - current
	_previous_health = current
	if damage > 0.0:
		add(-damage * rules.damage_penalty_multiplier, &"damage")


func _on_enemy_defeated(was_launched: bool, boss: bool) -> void:
	if boss:
		add(rules.boss_defeat_bonus, &"boss_defeat")
		return
	var bonus := rules.defeat_bonus
	if was_launched:
		bonus += rules.launched_defeat_bonus
	add(bonus, &"air_defeat" if was_launched else &"defeat")
