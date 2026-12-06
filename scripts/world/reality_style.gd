class_name RealityStyle
extends Resource

@export var id: StringName
@export var display_name: String
@export var silhouette_mode: bool = false
@export var shader: Shader
@export var parameters: Dictionary[StringName, Variant] = {}
@export var tint_flash: Color = Color.WHITE
## Página de quadrinho (tarefa 019): cor do papel e do nanquim da moldura nesta dimensão.
@export var page_paper: Color = Color(0.96, 0.93, 0.84)
@export var page_ink: Color = Color(0.05, 0.04, 0.07)
## Contorno dos vilões nesta dimensão, para roupa escura não sumir em fundo escuro.
## Alfa zero mantém o contorno preto de sempre; a largura multiplica a do modelo.
@export var character_outline: Color = Color(0.0, 0.0, 0.0, 0.0)
@export var character_outline_width: float = 1.0
## Piso de brilho dos vilões nesta dimensão (alfa; zero desliga). A cor preenche o que é preto.
@export var character_lift: Color = Color(0.0, 0.0, 0.0, 0.0)
## Intervalo sorteado entre travadas dos inimigos em segundos. Zero desliga o efeito.
@export var enemy_hiccup_interval: Vector2 = Vector2.ZERO
@export var enemy_hiccup_length: float = 0.0
## Intervalo sorteado em segundos de corrida. Zero desliga os tropeços.
@export var enemy_trip_interval: Vector2 = Vector2.ZERO
@export var enemy_trip_length: float = 0.0
