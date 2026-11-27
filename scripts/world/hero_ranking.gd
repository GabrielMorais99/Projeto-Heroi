class_name HeroRanking
extends Resource

# Rivais do ranking de heróis mostrado nos telões da cidade (nomes originais).
# A posição do jogador vem da Confiança atual (autoload Trust).

@export var player_name: String = "VOCÊ"
@export var rivals: Array[String] = []
@export var rival_trust: PackedFloat32Array = PackedFloat32Array()


# Lista ordenada por confiança: cada item é [nome, confiança, é_o_jogador].
func standings(player_trust: float) -> Array:
	var entries: Array = [[player_name, player_trust, true]]
	for index: int in mini(rivals.size(), rival_trust.size()):
		entries.append([rivals[index], rival_trust[index], false])
	entries.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1] > b[1] or (a[1] == b[1] and a[2]))
	return entries
