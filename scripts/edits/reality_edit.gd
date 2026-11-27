class_name RealityEdit
extends Resource

# Edição de Realidade (GDD 4.2): dados + comportamento na subclasse.
# Custos, tier mínimo e estilo vêm daqui; o EditCaster valida e chama execute().

@export var id: StringName
@export var display_name: String
@export_range(0, 4) var min_tier: int = 1
@export var trust_cost: float = 10.0
@export var cooldown: float = 6.0
@export var style: RealityStyle
@export var style_duration: float = 1.0
## Se tiver filtros aqui, o efeito alterna entre eles (ordem sorteada) a cada `style_cycle_step` s
## durante `style_duration`, em vez de usar só `style`.
@export var style_cycle: Array[RealityStyle] = []
@export var style_cycle_step: float = 0.1


func can_execute(_caster: PlayerController) -> bool:
	return true


func display_label(_caster: PlayerController) -> String:
	return display_name


func cooldown_for(_caster: PlayerController) -> float:
	return cooldown


## A cola confirma depois da mira. Os demais poderes confirmam no mesmo instante.
func begin_cast(caster: PlayerController, applied: Callable) -> void:
	var duration := cooldown_for(caster)
	execute(caster)
	applied.call(duration)


func execute(_caster: PlayerController) -> void:
	pass


# Alvos válidos: na mesma camada do herói e dentro do raio.
func targets_in_radius(caster: PlayerController, radius: float) -> Array[EditTarget]:
	var found: Array[EditTarget] = []
	for node: Node in caster.get_tree().get_nodes_in_group(&"edit_targets"):
		var target := node as EditTarget
		if target and target.is_valid_target() \
				and target.body.global_position.distance_to(caster.global_position) <= radius:
			found.append(target)
	return found
