class_name CartaHabilidad
extends Button
## Reusable black-market card: displays one perk and forwards clicks to the shop.

## Emitted when the player clicks an affordable card.
signal habilidad_comprada(habilidad: HabilidadData)

@export var font: Font

@onready var icono: TextureRect = $Contenedor/Icono
@onready var nombre: Label = $Contenedor/Nombre
@onready var descripcion: Label = $Contenedor/Descripcion
@onready var precio: Label = $Contenedor/Precio

var datos: HabilidadData = null


func _ready() -> void:
	# The 30x42 perk art fills the whole 120x168 button (4x pixel scale).
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_SCALE
	if font != null:
		for label: Label in [nombre, descripcion, precio]:
			label.add_theme_font_override("font", font)
	pressed.connect(_on_pressed)


## Fills the card and disables it when the player cannot afford the perk.
func configurar(datos: HabilidadData, dinero_jugador: int) -> void:
	self.datos = datos
	visible = datos != null
	if datos == null:
		return
	icono.texture = datos.icono
	nombre.text = datos.nombre
	descripcion.text = datos.descripcion
	precio.text = "PRICE: %d" % datos.precio
	disabled = dinero_jugador < datos.precio
	precio.modulate = Color.WHITE if not disabled else Color(0.65, 0.65, 0.65)


func _on_pressed() -> void:
	if datos == null or disabled:
		return
	habilidad_comprada.emit(datos)
