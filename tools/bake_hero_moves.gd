extends SceneTree
## Grava os golpes, esquivas e posturas de HeroMoves como biblioteca de animação do Godot,
## para abrir e afinar no editor (curvas, tempos, chaves) em vez de mexer em tabelas.
## Uso:  godot_console --headless --path . -s tools/bake_hero_moves.gd
## Atenção: sobrescreve o arquivo. Ajustes feitos à mão no editor se perdem ao rodar de novo;
## para preservar, salve a animação ajustada com outro nome ou tire-a de HeroMoves.MOVES.

const MODEL := "res://assets/models/protagonista/protagonista.vrm"
const OUT := "res://assets/models/protagonista/hero_moves.res"
const HAND_TWIST := 90.0


func _initialize() -> void:
	var model: Node3D = load(MODEL).instantiate()
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var library := HeroMoves.build(skeleton, HAND_TWIST)
	var error := ResourceSaver.save(library, OUT)
	print("SALVO ", OUT, " erro=", error, " animacoes=", library.get_animation_list())
	model.free()
	quit(error)
