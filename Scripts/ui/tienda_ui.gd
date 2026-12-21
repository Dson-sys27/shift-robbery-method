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
## Other UI layers hidden while buying, restored when the shop closes.
var _hidden_ui: Array[Node] = []


func _ready() -> void:
	if pool_habilidades.is_empty():
		pool_habilidades = ShopCatalog.get_all_habilidades()
	if fondo != null:
		fondo_rect.texture = fondo
		fondo_rect.stretch_mode = TextureRect.STRETCH_SCALE
	if font != null:
		for control: Control in [dinero_label, cerrar_button]:
			control.add_theme_font_override("font", font)
	cartas.append($Panel/Contenido/Cartas/Carta1 as CartaHabilidad)
	cartas.append($Panel/Contenido/Cartas/Carta2 as CartaHabilidad)
	cartas.append($Panel/Contenido/Cartas/Carta3 as CartaHabilidad)
	for carta in cartas:
		carta.habilidad_comprada.connect(_on_habilidad_comprada)
	cerrar_button.pressed.connect(_on_cerrar_pressed)
	if not GameManager.total_bounty_changed.is_connected(_on_bounty_changed):
		GameManager.total_bounty_changed.connect(_on_bounty_changed)
	_on_bounty_changed(GameManager.total_bounty)


## Opens a new shop visit: builds 3 random offers (2 active gadgets + 1 permanent upgrade).
func abrir(dinero_actual: int) -> void:
	_pool_visita.clear()
	var offers := ShopCatalog.pick_shop_offers(
		2,
		1,
		GameManager.inventory,
		GameManager.permanent_upgrades,
		0,
		GameManager.has_vip_discount())
	for offer in offers:
		var item := offer["data"] as HabilidadData
		if item != null:
			_pool_visita.append(item)
	_hide_other_ui()
	visible = true
	refrescar_tienda(dinero_actual)


## Fills the three cards from the current visit's pool.
func refrescar_tienda(dinero_actual: int) -> void:
	_dinero_actual = dinero_actual
	dinero_label.text = "BOUNTY: $%d" % dinero_actual
	var bag_full := GameManager.inventory.size() >= GameManager.get_max_inventory_slots()
	var has_vip := GameManager.has_vip_discount()
	for i in range(cartas.size()):
		var carta := cartas[i]
		if i < _pool_visita.size():
			var item := _pool_visita[i]
			var spec := ShopCatalog.get_spec(item.id)
			if not spec.is_empty():
				item.precio = ShopCatalog.get_effective_price(spec, has_vip)
			var is_perm := ShopCatalog.is_permanent(item.id)
			var blocked := (not is_perm and bag_full) or not GameManager.can_buy_shop_item(item.id)
			var effective_funds := 0 if blocked else dinero_actual
			carta.configurar(item, effective_funds)
			carta.visible = true
		else:
			carta.configurar(null, dinero_actual)
			carta.visible = false


## Hides the shop, restores the gameplay UI and lets the caller resume the turn.
func cerrar() -> void:
	visible = false
	_restore_other_ui()
	tienda_cerrada.emit()


## Only the shop UI is visible while buying (HUD, overlay, etc. are hidden).
func _hide_other_ui() -> void:
	_hidden_ui.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if _is_inside_shop(node):
			continue
		for child in node.get_children():
			stack.append(child)
		if node is CanvasLayer or node is Control:
			if node.visible:
				_hidden_ui.append(node)
				node.visible = false
	# The security overlay is drawn by a Node2D, so it needs its own group.
	for node in get_tree().get_nodes_in_group("security_overlay"):
		if node is CanvasItem and node.visible and not _is_inside_shop(node) and not _hidden_ui.has(node):
			_hidden_ui.append(node)
			node.visible = false


func _is_inside_shop(node: Node) -> bool:
	var current: Node = node
	while current != null:
		if current == self:
			return true
		current = current.get_parent()
	return false


func _restore_other_ui() -> void:
	for node in _hidden_ui:
		if is_instance_valid(node):
			node.visible = true
	_hidden_ui.clear()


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
