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

const CARD_FRAME_BG: Texture2D = preload("res://Textures/UI/black_market/perks/add_1_move_perk.png")

var datos: HabilidadData = null
var _custom_backdrop: PanelContainer = null
var _custom_icon: TextureRect = null


func _ready() -> void:
	# The 30x42 perk art fills the whole button at the shop's current scale.
	icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode = TextureRect.STRETCH_SCALE
	_build_gadget_overlay()
	if font != null:
		precio.add_theme_font_override("font", font)
	for label: Label in [nombre, descripcion]:
		label.add_theme_font_override("font", UiSettings.get_ui_font())
	nombre.add_theme_font_size_override("font_size", 16)
	descripcion.add_theme_font_size_override("font_size", 13)
	pressed.connect(_on_pressed)


func _build_gadget_overlay() -> void:
	_custom_backdrop = PanelContainer.new()
	_custom_backdrop.visible = false
	_custom_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_custom_backdrop.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.08, 0.11, 0.16, 0.96), UiSettings.ACCENT_GOLD, 12, 12, 5))
	$Contenedor.add_child(_custom_backdrop)
	$Contenedor.move_child(_custom_backdrop, 1)

	_custom_icon = TextureRect.new()
	_custom_icon.visible = false
	_custom_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_custom_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_custom_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_custom_icon.offset_left = 44.0
	_custom_icon.offset_top = 26.0
	_custom_icon.offset_right = 185.5
	_custom_icon.offset_bottom = 166.0
	$Contenedor.add_child(_custom_icon)
	$Contenedor.move_child(_custom_icon, 2)


## Fills the card and disables it when the player cannot afford the perk.
func configurar(datos: HabilidadData, dinero_jugador: int) -> void:
	self.datos = datos
	visible = datos != null
	if datos == null:
		return
	var is_card_sheet := datos.icono != null and datos.icono.get_width() == 30 and datos.icono.get_height() == 42
	if is_card_sheet:
		icono.visible = true
		icono.texture = datos.icono
		if _custom_backdrop != null:
			_custom_backdrop.visible = false
			_custom_icon.visible = false
	else:
		icono.visible = false
		if _custom_backdrop != null:
			var is_perm := ShopCatalog.is_permanent(datos.id)
			_custom_backdrop.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(
					Color(0.13, 0.08, 0.21, 0.96) if is_perm else Color(0.08, 0.11, 0.16, 0.96),
					Color(0.78, 0.52, 1.0, 1.0) if is_perm else UiSettings.ACCENT_GOLD,
					12, 12, 5))
			_custom_backdrop.visible = true
			_custom_icon.visible = true
			_custom_icon.texture = datos.icono
	var prefix := "★ " if ShopCatalog.is_permanent(datos.id) else ""
	nombre.text = prefix + datos.nombre
	descripcion.text = datos.descripcion
	precio.text = "$%d" % datos.precio
	disabled = dinero_jugador < datos.precio
	precio.modulate = Color.WHITE if not disabled else Color(0.65, 0.65, 0.65)


func _on_pressed() -> void:
	if datos == null or disabled:
		return
	habilidad_comprada.emit(datos)
