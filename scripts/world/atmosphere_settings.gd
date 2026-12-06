class_name AtmosphereSettings
extends Resource

@export_group("Tonemap")
## Curva de conversão da imagem HDR. Linear mantém as cores chapadas dos toons
## (AgX e Filmic desbotavam neon e letreiros); o excesso do neon vira halo no brilho.
@export var tonemap_mode: Environment.ToneMapper = Environment.TONE_MAPPER_LINEAR
## Multiplicador de exposição da cena.
@export_range(0.1, 4.0, 0.01) var tonemap_exposure: float = 1.0
## Branco de referência da curva selecionada (o Linear ignora).
@export_range(1.0, 32.0, 0.01) var tonemap_white: float = 1.0

@export_group("Brilho")
## Corte de luminosidade para formar o halo.
@export_range(0.0, 4.0, 0.01) var glow_hdr_threshold: float = 1.0
## Faixa acima do corte em que o halo ganha força.
@export_range(0.01, 4.0, 0.01) var glow_hdr_scale: float = 0.35
## Contribuição da imagem abaixo do corte.
@export_range(0.0, 1.0, 0.01) var glow_bloom: float = 0.0
## Intensidade do halo composto sobre a cena.
@export_range(0.0, 2.0, 0.01) var glow_intensity: float = 0.8
## Pesos dos sete níveis de desfoque, do menor ao maior.
@export var glow_levels: PackedFloat32Array = PackedFloat32Array([0.0, 0.8, 0.45, 0.25, 0.1, 0.0, 0.0])
## Modo de composição do halo.
@export var glow_blend_mode: Environment.GlowBlendMode = Environment.GLOW_BLEND_MODE_SCREEN

@export_group("Névoa de profundidade")
## Cor que separa os planos da cidade.
@export var fog_color: Color = Color("2a2350")
## Distância em metros em que começa a névoa.
@export_range(0.0, 300.0, 1.0) var fog_depth_begin: float = 25.0
## Distância em metros em que a névoa atinge a densidade máxima.
@export_range(1.0, 500.0, 1.0) var fog_depth_end: float = 150.0
## Densidade máxima nos planos distantes.
@export_range(0.0, 1.0, 0.01) var fog_density: float = 0.78
## Curva de crescimento da névoa com a distância.
@export_exp_easing var fog_depth_curve: float = 1.25
## Parcela da névoa aplicada sobre o céu.
@export_range(0.0, 1.0, 0.01) var fog_sky_affect: float = 0.25

@export_group("Névoa volumétrica")
## Habilita a névoa iluminada pelos postes e refletores.
@export var volumetric_fog_enabled: bool = true
## Quantidade de névoa no ar.
@export_range(0.0, 0.1, 0.001) var volumetric_fog_density: float = 0.008
## Tom da névoa ao receber luz.
@export var volumetric_fog_albedo: Color = Color("b6a5ed")

@export_group("Céu")
## Cor no alto do céu.
@export var sky_top: Color = Color("14102c")
## Tom intermediário do gradiente.
@export var sky_middle: Color = Color("363674")
## Brilho da cidade junto ao horizonte.
@export var sky_horizon: Color = Color("8e456e")
## Tom principal das nuvens.
@export var cloud_base: Color = Color("4a4384")
## Tom da parte inferior das nuvens, tingida pela luz da cidade.
@export var cloud_rim: Color = Color("824a81")
## Cor do disco e do halo lunar.
@export var moon_color: Color = Color("f2ddff")
## Raio angular da lua em radianos.
@export_range(0.005, 0.1, 0.001) var moon_radius: float = 0.028
## Intensidade do halo lunar.
@export_range(0.0, 1.0, 0.01) var moon_halo: float = 0.24
## Fração de células do céu com estrela.
@export_range(0.0, 1.0, 0.001) var star_density: float = 0.025
## Intensidade máxima das estrelas.
@export_range(0.0, 1.0, 0.01) var star_brightness: float = 0.72

@export_group("Filme")
## Amplitude do grão na imagem.
@export_range(0.0, 0.15, 0.001) var grain: float = 0.035
## Escurecimento máximo dos cantos.
@export_range(0.0, 1.0, 0.01) var vignette: float = 0.3
## Deslocamento dos canais de cor nas bordas, em pixels.
@export_range(0.0, 5.0, 0.1) var chromatic_aberration_px: float = 1.5

@export_group("Modo 2D")
## Escala do brilho com a câmera ortográfica.
@export_range(0.0, 1.0, 0.01) var glow_2d_scale: float = 0.5
## Escala do grão sobre o filtro de estilo.
@export_range(0.0, 1.0, 0.01) var grain_2d_scale: float = 0.5
## Fundo chapado no 2D: de lado, a câmera ortográfica só veria a faixa do horizonte
## do céu, que os filtros de estilo transformariam numa mancha clara sob o chão.
@export var background_2d_color: Color = Color(0.07, 0.09, 0.2)
