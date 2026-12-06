class_name OutlineSettings extends Resource

## Cores do traço no Real e no papel da camada Silhueta.
@export var line_color: Color = Color("#16112a")
@export var silhouette_line_color: Color = Color("#6b6499")
@export_range(0.0, 1.0, 0.01) var opacity: float = 0.85

## Larguras em pixels na altura de referência.
@export_range(0.1, 8.0, 0.1) var width_near_px: float = 2.0
@export_range(0.1, 8.0, 0.1) var width_far_px: float = 1.0

## Distâncias em metros que delimitam a transição de largura.
@export_range(0.0, 200.0, 0.1) var width_near_distance: float = 8.0
@export_range(0.1, 300.0, 0.1) var width_far_distance: float = 45.0
@export_range(1.0, 4320.0, 1.0) var reference_height: float = 1080.0

## Intervalo em metros em que a névoa apaga o traço.
@export_range(0.0, 300.0, 0.1) var fade_begin: float = 60.0
@export_range(0.1, 500.0, 0.1) var fade_end: float = 140.0

## Salto relativo de profundidade na perspectiva.
@export_range(0.001, 1.0, 0.001) var depth_sensitivity: float = 0.04

## Salto de profundidade em metros na ortográfica.
@export_range(0.01, 10.0, 0.01) var ortho_depth_threshold: float = 0.4

## Ângulo mínimo entre normais para realçar uma quina.
@export_range(0.0, 180.0, 0.1) var crease_angle_deg: float = 40.0

## Sobrepõe o traço do cenário aos estilos de página quando habilitado.
@export var enabled_in_2d: bool = false
