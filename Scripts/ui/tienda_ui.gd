extends CanvasLayer
## Black-market shop shown in the Invest phase. Offers three random perks from
## the configured pool and forwards purchases to the run/prototype integrator.

## Emitted after a successful purchase; the receiver spends the money and applies the perk.
signal habilidad_adquirida(habilidad: HabilidadData)
## Emitted when the player closes the shop.
signal tienda_cerrada

## Perks available for this shop. Falls back to the three example resources.
@export var pool_habilidades: Array[HabilidadData] = []
## 125x80 layout texture used as the panel background.
@export var fondo: Texture2D
@export var font: Font

const DEFAULT_POOL := [
	preload("res://Resources/skills/movimiento_extra.tres"),
	preload("res://Resources/skills/paso_silencioso.tres"),
	preload("res://Resources/skills/que_suertudo.tres"),
]

@onready var fondo_rect: TextureRect = $Panel/Fondo
@onready var dinero_label: Label = $Panel/Contenido/Dinero
@onready var cerrar_button: Button = $Panel/Contenido/Cerrar
@onready var cartas: Array[CartaHabilidad] = []

var _dinero_actual: int = 0
var _pool_visita: Array[HabilidadData] = []


func _ready() -> void:
	if pool_habilidades.is_empty():
		for skill in DEFAULT_POOL:
			pool_habilidades.append(skill as HabilidadData)
	if fondo != null:
		fondo_rect.texture = fondo
		fondo_rect.stretch_mode = TextureRect.STRETCH_SCALE
	if font != null:
		for control: Control in [dinero_label, cerrar_button]:
			control.add_theme_font_override("font", font)
			control.add_theme_font_size_override("font_size", 18)
	cartas.append($Panel/Contenido/Cartas/Carta1 as CartaHabilidad)
	cartas.append($Panel/Contenido/Cartas/Carta2 as CartaHabilidad)
	cartas.append($Panel/Contenido/Cartas/Carta3 as CartaHabilidad)
	for carta in cartas:
		carta.habilidad_comprada.connect(_on_habilidad_comprada)
	cerrar_button.pressed.connect(_on_cerrar_pressed)
	if not GameManager.bounty_changed.is_connected(_on_bounty_changed):
		GameManager.bounty_changed.connect(_on_bounty_changed)
	_on_bounty_changed(GameManager.bounty)


## Opens a new shop visit: the pool of this visit starts from the full config.
func abrir(dinero_actual: int) -> void:
	_pool_visita = pool_habilidades.duplicate()
	visible = true
	refrescar_tienda(dinero_actual)


## Copies and shuffles the remaining pool, then fills the three cards.
func refrescar_tienda(dinero_actual: int) -> void:
	_dinero_actual = dinero_actual
	dinero_label.text = "BOUNTY: %d" % dinero_actual
	var candidatas := _pool_visita.duplicate()
	candidatas.shuffle()
	for i in range(cartas.size()):
		var carta := cartas[i]
		if i < candidatas.size():
			carta.configurar(candidatas[i], dinero_actual)
			carta.visible = true
		else:
			carta.configurar(null, dinero_actual)
			carta.visible = false


## Hides the shop and lets the caller resume the phase/turn.
func cerrar() -> void:
	visible = false
	tienda_cerrada.emit()


func _on_habilidad_comprada(habilidad: HabilidadData) -> void:
	if habilidad == null or habilidad.precio > _dinero_actual:
		return
	# The same perk cannot be offered again during this visit.
	_pool_visita.erase(habilidad)
	habilidad_adquirida.emit(habilidad)
	refrescar_tienda(_dinero_actual)


func _on_bounty_changed(value: int) -> void:
	_dinero_actual = value
	if visible:
		refrescar_tienda(value)


func _on_cerrar_pressed() -> void:
	cerrar()
