class_name ShopCatalog
extends RefCounted
## Central catalog of usable tactical heist gadgets and run-permanent passive
## upgrades offered in both InvestPhase (F5) and TiendaUI (F6/F1) (S58, S66).
## TODO: final gadget/upgrade list, prices and slot cap are not confirmed (P39, P88, P90 / S58, S66).

const KIND_GADGET := "gadget"
const KIND_PERMANENT := "permanent"
const VIP_DISCOUNT_FACTOR := 0.8

const ICON_CAMERA: Texture2D = preload("res://Textures/Security/cameraSprite.png")
const ICON_PICK: Texture2D = preload("res://Textures/Icons/icon_hook_pick.png")
const ICON_WRENCH: Texture2D = preload("res://Textures/Icons/icon_tension_wrench.png")
const ICON_EMP: Texture2D = preload("res://Textures/Icons/icon_emp.png")
const ICON_BOMB: Texture2D = preload("res://Textures/Icons/icon_bomb.png")
const ICON_ADRENALINE: Texture2D = preload("res://Textures/Icons/icon_adrenalina.png")
const ICON_MAGNET: Texture2D = preload("res://Textures/Icons/icon_magnet.png")
const ICON_BRUSH: Texture2D = preload("res://Textures/Icons/icon_brush.png")
const ICON_DECOY: Texture2D = preload("res://Textures/Icons/icon_senuelo.png")
const SHEET_DARDO: Texture2D = preload("res://Textures/Icons/icon_dardo.png")

# New active gadget icons (S66)
const ICON_FLASHBANG: Texture2D = preload("res://Textures/Icons/icon_flashbang.png")
const ICON_BADGE: Texture2D = preload("res://Textures/Icons/icon_badge.png")
const ICON_RADIO_JAMMER: Texture2D = preload("res://Textures/Icons/icon_radio_jammer.png")
const ICON_WARP_BEACON: Texture2D = preload("res://Textures/Icons/icon_warp_beacon.png")

# Permanent run-upgrade icons (S66)
const ICON_BOOTS_SPRINT: Texture2D = preload("res://Textures/Icons/icon_boots_sprint.png")
const ICON_SILENT_BOOTS: Texture2D = preload("res://Textures/Icons/icon_silent_boots.png")
const ICON_GOLDEN_GLOVES: Texture2D = preload("res://Textures/Icons/icon_golden_gloves.png")
const ICON_UTILITY_BELT: Texture2D = preload("res://Textures/Icons/icon_utility_belt.png")
const ICON_STETHOSCOPE: Texture2D = preload("res://Textures/Icons/icon_stethoscope.png")
const ICON_GHOST_ALIAS: Texture2D = preload("res://Textures/Icons/icon_ghost_alias.png")
const ICON_VIP_CARD: Texture2D = preload("res://Textures/Icons/icon_vip_card.png")

## Tight square crop around the standalone dart sprite (row 5, col 0 of icon_dardo.png).
const REGION_SOLO_DART := Rect2(6.0, 704.0, 18.0, 18.0)

static var _dart_atlas: AtlasTexture = null

const ITEM_SPECS: Array[Dictionary] = [
	# --- Active Usable Gadgets (14) ---
	{
		"id": "inhibidor_camara",
		"kind": KIND_GADGET,
		"price": 600,
		"name_key": "ITEM_CAM_JAMMER_NAME",
		"desc_key": "ITEM_CAM_JAMMER_DESC",
		"badge_key": "BADGE_CAM_OFF",
		"icon": ICON_CAMERA,
	},
	{
		"id": "abrecajas_silencioso",
		"kind": KIND_GADGET,
		"price": 900,
		"name_key": "ITEM_SAFE_CRACKER_NAME",
		"desc_key": "ITEM_SAFE_CRACKER_DESC",
		"badge_key": "BADGE_SAFE_SILENT",
		"icon": ICON_PICK,
	},
	{
		"id": "cortacircuitos_arco",
		"kind": KIND_GADGET,
		"price": 450,
		"name_key": "ITEM_ARCH_BYPASS_NAME",
		"desc_key": "ITEM_ARCH_BYPASS_DESC",
		"badge_key": "BADGE_ARCH_OFF",
		"icon": ICON_WRENCH,
	},
	{
		"id": "dardo_sedante",
		"kind": KIND_GADGET,
		"price": 850,
		"name_key": "ITEM_TRANQ_DART_NAME",
		"desc_key": "ITEM_TRANQ_DART_DESC",
		"badge_key": "BADGE_STUN_2T",
		"atlas_kind": "solo_dart",
	},
	{
		"id": "senuelo_sonoro",
		"kind": KIND_GADGET,
		"price": 400,
		"name_key": "ITEM_NOISE_DECOY_NAME",
		"desc_key": "ITEM_NOISE_DECOY_DESC",
		"badge_key": "BADGE_DECOY",
		"icon": ICON_DECOY,
	},
	{
		"id": "bomba_humo",
		"kind": KIND_GADGET,
		"price": 700,
		"name_key": "ITEM_SMOKE_BOMB_NAME",
		"desc_key": "ITEM_SMOKE_BOMB_DESC",
		"badge_key": "BADGE_SMOKE_1T",
		"icon": ICON_BOMB,
	},
	{
		"id": "adrenalina",
		"kind": KIND_GADGET,
		"price": 500,
		"name_key": "ITEM_ADRENALINE_NAME",
		"desc_key": "ITEM_ADRENALINE_DESC",
		"badge_key": "BADGE_PLUS_3_MOVES",
		"icon": ICON_ADRENALINE,
	},
	{
		"id": "pulso_emp",
		"kind": KIND_GADGET,
		"price": 1050,
		"name_key": "ITEM_EMP_PULSE_NAME",
		"desc_key": "ITEM_EMP_PULSE_DESC",
		"badge_key": "BADGE_EMP_2T",
		"icon": ICON_EMP,
	},
	{
		"id": "iman_botin",
		"kind": KIND_GADGET,
		"price": 650,
		"name_key": "ITEM_LOOT_MAGNET_NAME",
		"desc_key": "ITEM_LOOT_MAGNET_DESC",
		"badge_key": "BADGE_AUTO_GOLD",
		"icon": ICON_MAGNET,
	},
	{
		"id": "borrador_pistas",
		"kind": KIND_GADGET,
		"price": 500,
		"name_key": "ITEM_TRACE_ERASER_NAME",
		"desc_key": "ITEM_TRACE_ERASER_DESC",
		"badge_key": "BADGE_CLEAN_2",
		"icon": ICON_BRUSH,
	},
	{
		"id": "granada_cegadora",
		"kind": KIND_GADGET,
		"price": 850,
		"name_key": "ITEM_FLASHBANG_NAME",
		"desc_key": "ITEM_FLASHBANG_DESC",
		"badge_key": "BADGE_FLASH_AREA",
		"icon": ICON_FLASHBANG,
	},
	{
		"id": "placa_falsa",
		"kind": KIND_GADGET,
		"price": 750,
		"name_key": "ITEM_FAKE_BADGE_NAME",
		"desc_key": "ITEM_FAKE_BADGE_DESC",
		"badge_key": "BADGE_SHIELD_1",
		"icon": ICON_BADGE,
	},
	{
		"id": "inhibidor_radio",
		"kind": KIND_GADGET,
		"price": 650,
		"name_key": "ITEM_RADIO_JAMMER_NAME",
		"desc_key": "ITEM_RADIO_JAMMER_DESC",
		"badge_key": "BADGE_DELAY_4R",
		"icon": ICON_RADIO_JAMMER,
	},
	{
		"id": "baliza_escape",
		"kind": KIND_GADGET,
		"price": 950,
		"name_key": "ITEM_WARP_BEACON_NAME",
		"desc_key": "ITEM_WARP_BEACON_DESC",
		"badge_key": "BADGE_WARP_EXIT",
		"icon": ICON_WARP_BEACON,
	},
	# --- Permanent Run Upgrades (7, S66) ---
	{
		"id": "zapatillas_fuga",
		"kind": KIND_PERMANENT,
		"price": 1350,
		"name_key": "UPGRADE_RUNNER_SHOES_NAME",
		"desc_key": "UPGRADE_RUNNER_SHOES_DESC",
		"badge_key": "BADGE_PERM_MOVE",
		"icon": ICON_BOOTS_SPRINT,
	},
	{
		"id": "botas_sigilo",
		"kind": KIND_PERMANENT,
		"price": 1100,
		"name_key": "UPGRADE_SILENT_BOOTS_NAME",
		"desc_key": "UPGRADE_SILENT_BOOTS_DESC",
		"badge_key": "BADGE_PERM_SILENT",
		"icon": ICON_SILENT_BOOTS,
	},
	{
		"id": "guantes_oro",
		"kind": KIND_PERMANENT,
		"price": 1200,
		"name_key": "UPGRADE_GOLDEN_GLOVES_NAME",
		"desc_key": "UPGRADE_GOLDEN_GLOVES_DESC",
		"badge_key": "BADGE_PERM_LOOT",
		"icon": ICON_GOLDEN_GLOVES,
	},
	{
		"id": "cinturon_tactico",
		"kind": KIND_PERMANENT,
		"price": 950,
		"name_key": "UPGRADE_UTILITY_BELT_NAME",
		"desc_key": "UPGRADE_UTILITY_BELT_DESC",
		"badge_key": "BADGE_PERM_SLOTS",
		"icon": ICON_UTILITY_BELT,
	},
	{
		"id": "estetoscopio_pro",
		"kind": KIND_PERMANENT,
		"price": 1300,
		"name_key": "UPGRADE_STETHOSCOPE_NAME",
		"desc_key": "UPGRADE_STETHOSCOPE_DESC",
		"badge_key": "BADGE_PERM_SAFE",
		"icon": ICON_STETHOSCOPE,
	},
	{
		"id": "identidad_falsa",
		"kind": KIND_PERMANENT,
		"price": 1150,
		"name_key": "UPGRADE_GHOST_ALIAS_NAME",
		"desc_key": "UPGRADE_GHOST_ALIAS_DESC",
		"badge_key": "BADGE_PERM_ALIAS",
		"icon": ICON_GHOST_ALIAS,
	},
	{
		"id": "tarjeta_vip",
		"kind": KIND_PERMANENT,
		"price": 850,
		"name_key": "UPGRADE_VIP_CARD_NAME",
		"desc_key": "UPGRADE_VIP_CARD_DESC",
		"badge_key": "BADGE_PERM_VIP",
		"icon": ICON_VIP_CARD,
	},
]


## True when [param item_id] is a run-permanent passive upgrade rather than a consumable gadget.
static func is_permanent(item_id: String) -> bool:
	for spec in ITEM_SPECS:
		if str(spec["id"]) == item_id:
			return str(spec.get("kind", KIND_GADGET)) == KIND_PERMANENT
	return false


## Returns one spec Dictionary by [param item_id] (with resolved icon), or an empty Dictionary.
static func get_spec(item_id: String) -> Dictionary:
	for spec in ITEM_SPECS:
		if str(spec["id"]) == item_id:
			var resolved := spec.duplicate()
			resolved["icon"] = _resolve_icon(spec)
			return resolved
	return {}


## Computes the effective shop price, applying the 20% Black Market VIP discount when owned.
static func get_effective_price(spec: Dictionary, has_vip_discount: bool = false) -> int:
	var base_price := int(spec.get("price", 600))
	if not has_vip_discount or str(spec.get("id", "")) == "tarjeta_vip":
		return base_price
	return maxi(int(round(float(base_price) * VIP_DISCOUNT_FACTOR / 25.0)) * 25, 50)


## Builds a localized HabilidadData resource for [param spec].
static func make_habilidad(spec: Dictionary, has_vip_discount: bool = false) -> HabilidadData:
	var item := HabilidadData.new()
	item.id = str(spec.get("id", ""))
	item.precio = get_effective_price(spec, has_vip_discount)
	item.nombre = TranslationServer.translate(str(spec.get("name_key", item.id)))
	item.descripcion = TranslationServer.translate(str(spec.get("desc_key", "")))
	item.icono = _resolve_icon(spec)
	return item


## Returns all shop catalog items (gadgets + permanent upgrades) as HabilidadData resources.
static func get_all_habilidades(has_vip_discount: bool = false) -> Array[HabilidadData]:
	var result: Array[HabilidadData] = []
	for spec in ITEM_SPECS:
		result.append(make_habilidad(spec, has_vip_discount))
	return result


## Picks a mixed Black Market shelf: up to [param gadget_count] active gadgets
## plus up to [param permanent_count] unowned permanent upgrades (backfilling
## any leftover permanent slots with extra gadgets once all upgrades are owned).
static func pick_shop_offers(
		gadget_count: int,
		permanent_count: int,
		carried_gadgets: Array[String] = [],
		owned_permanents: Array[String] = [],
		seed_val: int = 0,
		has_vip_discount: bool = false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var pref_gadgets: Array[Dictionary] = []
	var fallback_gadgets: Array[Dictionary] = []
	var unowned_perms: Array[Dictionary] = []

	for spec in ITEM_SPECS:
		var item_id := str(spec["id"])
		var entry := _build_offer_entry(spec, has_vip_discount)
		if str(spec.get("kind", KIND_GADGET)) == KIND_PERMANENT:
			if not owned_permanents.has(item_id):
				unowned_perms.append(entry)
		elif carried_gadgets.has(item_id):
			fallback_gadgets.append(entry)
		else:
			pref_gadgets.append(entry)

	_shuffle_dicts(pref_gadgets, rng)
	_shuffle_dicts(fallback_gadgets, rng)
	_shuffle_dicts(unowned_perms, rng)

	var chosen_perms: Array[Dictionary] = []
	for i in range(mini(permanent_count, unowned_perms.size())):
		chosen_perms.append(unowned_perms[i])

	var target_gadgets := gadget_count + maxi(permanent_count - chosen_perms.size(), 0)
	var gadget_pool := pref_gadgets + fallback_gadgets
	var chosen_gadgets: Array[Dictionary] = []
	for i in range(mini(target_gadgets, gadget_pool.size())):
		chosen_gadgets.append(gadget_pool[i])

	return chosen_gadgets + chosen_perms


## Backward-compatible wrapper picking [param count] random offers (including at least 1 permanent when available).
static func pick_random_offers(count: int, excluded_ids: Array[String] = [], seed_val: int = 0) -> Array[Dictionary]:
	var perm_slots := 1 if count >= 3 else 0
	return pick_shop_offers(maxi(count - perm_slots, 0), perm_slots, excluded_ids, excluded_ids, seed_val, false)


static func _build_offer_entry(spec: Dictionary, has_vip_discount: bool) -> Dictionary:
	var entry := spec.duplicate()
	entry["icon"] = _resolve_icon(spec)
	entry["effective_price"] = get_effective_price(spec, has_vip_discount)
	entry["data"] = make_habilidad(spec, has_vip_discount)
	return entry


static func _resolve_icon(spec: Dictionary) -> Texture2D:
	var kind := str(spec.get("atlas_kind", ""))
	if kind == "solo_dart":
		if _dart_atlas == null:
			_dart_atlas = AtlasTexture.new()
			_dart_atlas.atlas = SHEET_DARDO
			_dart_atlas.region = REGION_SOLO_DART
		return _dart_atlas
	return spec.get("icon", null) as Texture2D


static func _shuffle_dicts(arr: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
