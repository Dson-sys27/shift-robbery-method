class_name ShopCatalog
extends RefCounted
## Central catalog of the 10 usable tactical heist gadgets offered randomly in
## both InvestPhase (F5) and TiendaUI (F6/F1) at fixed medium prices (S58).
## TODO: final gadget list, prices and slot cap are not confirmed (P39, P88, P90 / S58).

const ICON_CAMERA: Texture2D = preload("res://Textures/Security/cameraSprite.png")
const ICON_PICK: Texture2D = preload("res://Textures/Icons/icon_hook_pick.png")
const ICON_WRENCH: Texture2D = preload("res://Textures/Icons/icon_tension_wrench.png")
const ICON_ARCH: Texture2D = preload("res://Textures/Security/metal_detector_arch.png")
const ICON_BOMB: Texture2D = preload("res://Textures/Icons/icon_bomb.png")
const ICON_ADRENALINE: Texture2D = preload("res://Textures/Icons/icon_adrenalina.png")
const ICON_MAGNET: Texture2D = preload("res://Textures/Icons/icon_magnet.png")
const ICON_BRUSH: Texture2D = preload("res://Textures/Icons/icon_brush.png")
const SHEET_DARDO: Texture2D = preload("res://Textures/Icons/icon_dardo.png")
const SHEET_POTS: Texture2D = preload("res://Textures/Breakable/breakable pots.png")

## Tight square crop around the standalone dart sprite (row 5, col 0 of icon_dardo.png).
const REGION_SOLO_DART := Rect2(6.0, 704.0, 18.0, 18.0)
## Tight square crop around the intact small clay pot (top row of breakable pots.png).
const REGION_SMALL_POT := Rect2(95.0, 0.0, 18.0, 18.0)

static var _dart_atlas: AtlasTexture = null
static var _small_pot_atlas: AtlasTexture = null

const ITEM_SPECS: Array[Dictionary] = [
	{
		"id": "inhibidor_camara",
		"price": 650,
		"name_key": "ITEM_CAM_JAMMER_NAME",
		"desc_key": "ITEM_CAM_JAMMER_DESC",
		"badge_key": "BADGE_CAM_OFF",
		"icon": ICON_CAMERA,
	},
	{
		"id": "abrecajas_silencioso",
		"price": 950,
		"name_key": "ITEM_SAFE_CRACKER_NAME",
		"desc_key": "ITEM_SAFE_CRACKER_DESC",
		"badge_key": "BADGE_SAFE_SILENT",
		"icon": ICON_PICK,
	},
	{
		"id": "cortacircuitos_arco",
		"price": 550,
		"name_key": "ITEM_ARCH_BYPASS_NAME",
		"desc_key": "ITEM_ARCH_BYPASS_DESC",
		"badge_key": "BADGE_ARCH_OFF",
		"icon": ICON_WRENCH,
	},
	{
		"id": "dardo_sedante",
		"price": 900,
		"name_key": "ITEM_TRANQ_DART_NAME",
		"desc_key": "ITEM_TRANQ_DART_DESC",
		"badge_key": "BADGE_STUN_2T",
		"atlas_kind": "solo_dart",
	},
	{
		"id": "senuelo_sonoro",
		"price": 500,
		"name_key": "ITEM_NOISE_DECOY_NAME",
		"desc_key": "ITEM_NOISE_DECOY_DESC",
		"badge_key": "BADGE_DECOY",
		"atlas_kind": "small_pot",
	},
	{
		"id": "bomba_humo",
		"price": 750,
		"name_key": "ITEM_SMOKE_BOMB_NAME",
		"desc_key": "ITEM_SMOKE_BOMB_DESC",
		"badge_key": "BADGE_SMOKE_1T",
		"icon": ICON_BOMB,
	},
	{
		"id": "adrenalina",
		"price": 600,
		"name_key": "ITEM_ADRENALINE_NAME",
		"desc_key": "ITEM_ADRENALINE_DESC",
		"badge_key": "BADGE_PLUS_3_MOVES",
		"icon": ICON_ADRENALINE,
	},
	{
		"id": "pulso_emp",
		"price": 1100,
		"name_key": "ITEM_EMP_PULSE_NAME",
		"desc_key": "ITEM_EMP_PULSE_DESC",
		"badge_key": "BADGE_EMP_2T",
		"icon": ICON_ARCH,
	},
	{
		"id": "iman_botin",
		"price": 700,
		"name_key": "ITEM_LOOT_MAGNET_NAME",
		"desc_key": "ITEM_LOOT_MAGNET_DESC",
		"badge_key": "BADGE_AUTO_GOLD",
		"icon": ICON_MAGNET,
	},
	{
		"id": "borrador_pistas",
		"price": 650,
		"name_key": "ITEM_TRACE_ERASER_NAME",
		"desc_key": "ITEM_TRACE_ERASER_DESC",
		"badge_key": "BADGE_CLEAN_2",
		"icon": ICON_BRUSH,
	},
]


## Returns one spec Dictionary by [param item_id] (with resolved icon), or an empty Dictionary.
static func get_spec(item_id: String) -> Dictionary:
	for spec in ITEM_SPECS:
		if str(spec["id"]) == item_id:
			var resolved := spec.duplicate()
			resolved["icon"] = _resolve_icon(spec)
			return resolved
	return {}


## Builds a localized HabilidadData resource for [param spec].
static func make_habilidad(spec: Dictionary) -> HabilidadData:
	var item := HabilidadData.new()
	item.id = str(spec.get("id", ""))
	item.precio = int(spec.get("price", 600))
	item.nombre = TranslationServer.translate(str(spec.get("name_key", item.id)))
	item.descripcion = TranslationServer.translate(str(spec.get("desc_key", "")))
	item.icono = _resolve_icon(spec)
	return item


## Returns all 10 usable heist items as HabilidadData resources.
static func get_all_habilidades() -> Array[HabilidadData]:
	var result: Array[HabilidadData] = []
	for spec in ITEM_SPECS:
		result.append(make_habilidad(spec))
	return result


## Picks up to [param count] random distinct item offers, preferring items not
## currently carried in [param excluded_ids].
static func pick_random_offers(count: int, excluded_ids: Array[String] = [], seed_val: int = 0) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	var preferred: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for spec in ITEM_SPECS:
		var entry := spec.duplicate()
		entry["icon"] = _resolve_icon(spec)
		entry["data"] = make_habilidad(spec)
		if excluded_ids.has(str(spec["id"])):
			fallback.append(entry)
		else:
			preferred.append(entry)
	_shuffle_dicts(preferred, rng)
	_shuffle_dicts(fallback, rng)
	var pool := preferred + fallback
	var result: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		result.append(pool[i])
	return result


static func _resolve_icon(spec: Dictionary) -> Texture2D:
	var kind := str(spec.get("atlas_kind", ""))
	if kind == "solo_dart":
		if _dart_atlas == null:
			_dart_atlas = AtlasTexture.new()
			_dart_atlas.atlas = SHEET_DARDO
			_dart_atlas.region = REGION_SOLO_DART
		return _dart_atlas
	if kind == "small_pot":
		if _small_pot_atlas == null:
			_small_pot_atlas = AtlasTexture.new()
			_small_pot_atlas.atlas = SHEET_POTS
			_small_pot_atlas.region = REGION_SMALL_POT
		return _small_pot_atlas
	return spec.get("icon", null) as Texture2D


static func _shuffle_dicts(arr: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
