class_name OccurrenceScreen
extends Node3D

# Telão de plantão (tarefa 043): mostra no mundo o caso que o SurvivalDirector
# anunciou, onde ele acontece e em que pé está. Monta sozinho o painel e os textos;
# basta pôr o nó na cena e apontar `director`.

@export var director: SurvivalDirector
@export var size: Vector2 = Vector2(7.0, 3.2)
## Altura (m) do centro do painel acima do chão; 0 = sem poste.
@export var pole_height: float = 4.2
@export var back_color: Color = Color(0.05, 0.03, 0.12)
@export var band_color: Color = Color(0.92, 0.16, 0.2)
@export var text_color: Color = Color(0.93, 0.97, 1.0)
@export var accent_color: Color = Color(0.35, 0.95, 1.0)
@export var pixel_size: float = 0.006

var _tag: Label3D
var _headline: Label3D
var _caption: Label3D
var _place: Label3D
var _state: int = -1


func _ready() -> void:
	var toon: Shader = load("res://shaders/toon.gdshader")
	_board(toon, "Back", Vector3(0, pole_height, 0), Vector3(size.x, size.y, 0.12), back_color, false)
	_board(toon, "Band", Vector3(0, pole_height + size.y * 0.5 - 0.3, 0.07), Vector3(size.x, 0.6, 0.02), band_color, true)
	if pole_height > 0.0:
		var reach := pole_height - size.y * 0.5
		_board(toon, "Pole", Vector3(0, reach * 0.5, -0.05), Vector3(0.22, reach, 0.22), Color(0.2, 0.22, 0.28), false)
	# Os textos encolhem com o painel (as medidas valem para 7 × 3,2 m).
	var fit := minf(size.x / 7.0, size.y / 3.2)
	_tag = _label(Vector3(0, pole_height + size.y * 0.5 - 0.3, 0.09), 64, text_color)
	_headline = _label(Vector3(0, pole_height + size.y * 0.08, 0.07), int(82 * fit), text_color)
	_caption = _label(Vector3(0, pole_height - size.y * 0.2, 0.07), int(50 * fit), text_color)
	_place = _label(Vector3(0, pole_height - size.y * 0.5 + 0.3 * fit + 0.05, 0.07), int(60 * fit), accent_color)
	_headline.line_spacing = -10.0
	for label: Label3D in [_headline, _caption, _place]:
		label.width = (size.x - 0.5) / pixel_size
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if director:
		director.occurrence_announced.connect(_on_announced)
		# A escolha foi feita: o telão fica só com o caso que virou round.
		director.round_started.connect(func(_number: int, district: SurvivalDistrict) -> void:
			_show(director.occurrence, district))
		_show(director.occurrence, director.district)
	else:
		_show(null, null)


func _process(_delta: float) -> void:
	if director and director.phase != _state:
		_state = director.phase
		match director.phase:
			SurvivalDirector.Phase.FIGHT:
				_tag.text = "AO VIVO"
			SurvivalDirector.Phase.OVER:
				_tag.text = "FORA DO AR"
			_:
				_tag.text = "PLANTÃO"


func _on_announced(_number: int, occurrence: SurvivalOccurrence, district: SurvivalDistrict) -> void:
	_show(occurrence, district)


func _show(occurrence: SurvivalOccurrence, district: SurvivalDistrict) -> void:
	_tag.text = "PLANTÃO"
	_state = -1
	_headline.text = occurrence.title_for(district.title) if occurrence and district else "SEM OCORRÊNCIAS"
	_caption.text = occurrence.caption if occurrence else ""
	_place.text = "▶ %s" % district.title if district else ""
	# Duas ofertas: as manchetes encolhem e a segunda toma o lugar do rodapé.
	var other := director.alternative_district if director else null
	var two := other != null and director.alternative_occurrence != null and district == director.district
	if two:
		_caption.text = "ou"
		_place.text = director.alternative_occurrence.title_for(other.title)
	var fit := minf(size.x / 7.0, size.y / 3.2)
	_headline.font_size = int((54 if two else 82) * fit)
	_caption.font_size = int((40 if two else 50) * fit)
	_place.font_size = int((54 if two else 60) * fit)
	_headline.position.y = pole_height + size.y * (0.17 if two else 0.08)
	_caption.position.y = pole_height - size.y * (0.04 if two else 0.2)
	_place.position.y = pole_height - size.y * 0.26 if two else pole_height - size.y * 0.5 + 0.3 * fit + 0.05


func headline_text() -> String:
	return _headline.text


## Com duas ofertas, a manchete da segunda; senão, vazio.
func second_text() -> String:
	return _place.text if _caption.text == "ou" else ""


func _board(toon: Shader, part: String, at: Vector3, extent: Vector3, color: Color, glow: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var material := ShaderMaterial.new()
	material.shader = toon
	material.set_shader_parameter(&"albedo", color)
	if glow:
		material.set_shader_parameter(&"unlit", true)
	mesh.material = material
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	node.position = at
	add_child(node)


func _label(at: Vector3, font_size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = 0
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.modulate = color
	add_child(label)
	return label
