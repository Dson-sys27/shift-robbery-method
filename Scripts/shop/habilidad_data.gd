class_name HabilidadData
extends Resource
## Static data for one black-market perk bought during the Invest phase.
## The effect itself is applied by GameManager from [member id].

## Stable key used by the `match` that applies the effect.
@export var id: String = ""
## Name shown on the shop card.
@export var nombre: String = ""
## Short explanation shown on the shop card.
@export_multiline var descripcion: String = ""
## Price in the prototype score (`GameManager.bounty`).
@export var precio: int = 0
## 30x42 pixel-art icon from Textures/UI/black_market/perks.
@export var icono: Texture2D
