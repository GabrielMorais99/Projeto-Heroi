class_name TrustBillboard
extends Node3D

# Telão de ranking ao vivo: mostra o top `rows` de heróis por confiança e move a
# linha do jogador conforme o autoload Trust muda. As linhas são Label3D criadas
# aqui; a moldura e o fundo do telão ficam na cena.

@export var ranking: HeroRanking
@export_range(1, 8) var rows: int = 5
@export var row_height: float = 0.9
@export var width: float = 8.0
@export var font_size: int = 96
@export var pixel_size: float = 0.007
@export var text_color: Color = Color(0.93, 0.97, 1.0)
@export var player_color: Color = Color(1.0, 0.86, 0.2)

var _names: Array[Label3D] = []
var _values: Array[Label3D] = []


func _ready() -> void:
	for index: int in rows:
		var y := -row_height * index
		_names.append(_make_label(Vector3(-width * 0.5, y, 0.0), HORIZONTAL_ALIGNMENT_LEFT))
		_values.append(_make_label(Vector3(width * 0.5, y, 0.0), HORIZONTAL_ALIGNMENT_RIGHT))
	Trust.trust_changed.connect(_on_trust_changed)
	_refresh(Trust.value)


func _make_label(at: Vector3, alignment: HorizontalAlignment) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.horizontal_alignment = alignment
	label.offset.x = 0.0
	add_child(label)
	return label


func _on_trust_changed(value: float, _delta: float, _reason: StringName) -> void:
	_refresh(value)


func _refresh(player_trust: float) -> void:
	if not ranking:
		return
	var standings := ranking.standings(player_trust)
	# O jogador sempre aparece: se estiver fora do top, ocupa a última linha.
	var player_place := 0
	for index: int in standings.size():
		if standings[index][2]:
			player_place = index
	for row: int in rows:
		var place := row
		if row == rows - 1 and player_place >= rows:
			place = player_place
		if place >= standings.size():
			_names[row].text = ""
			_values[row].text = ""
			continue
		var entry: Array = standings[place]
		var color := player_color if entry[2] else text_color
		_names[row].text = "%d  %s" % [place + 1, entry[0]]
		_values[row].text = "%d%%" % roundi(entry[1])
		_names[row].modulate = color
		_values[row].modulate = color
