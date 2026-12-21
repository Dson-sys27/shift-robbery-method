extends InteractivePref

const BASE_WIN_CHANCE: float = 0.06
const MISS_CHANCE_STEP: float = 0.015
const MAX_WIN_CHANCE: float = 0.10

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D
@onready var p : float = BASE_WIN_CHANCE
@onready var racha : int = 0
## True while a pull is being resolved; blocks extra pulls and walking away.
var _spinning := false

func _ready() -> void:
	super()
	sprite.play("off")


## Called by GameManager when the player presses E inside this room.
func interact() -> void:
	if _spinning or not GameManager.is_player_turn():
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null and bool(player_node.get("is_moving")):
		return
	_spinning = true
	# The player stays put until the pull ends, so the move is always charged.
	if player_node != null:
		player_node.set("is_moving", true)
	var win_chance := p
	# "Que suertudo" triples the win chance for one day, capped at 25% (S32, S61).
	if GameManager.has_skill("que_suertudo"):
		win_chance = minf(win_chance * 3.0, 0.25)
	var temp_p := randf()
	if temp_p < win_chance:
		sprite.play("winner")
		var day := GameManager.get_current_day()
		var raw := 250 + (day - 1) * 50 + randi_range(0, 150) + racha * 40
		var payout := int(round(float(raw) / 25.0)) * 25
		GameManager.bounty += payout
		GameManager.play_coins_sfx()
		GameManager.show_world_floater(
			global_position + Vector2(0, -16),
			"+$%d!" % payout,
			UiSettings.ACCENT_GOLD)
		p = BASE_WIN_CHANCE
		racha = 0
	else:
		sprite.play("loser")
		racha += 1
		p = minf(p + MISS_CHANCE_STEP, MAX_WIN_CHANCE)
	emit_alert()
	await sprite.animation_finished
	sprite.play("off")
	_spinning = false
	if not is_instance_valid(player_node):
		return
	player_node.set("is_moving", false)
	if player_node.has_method("consume_move"):
		player_node.call("consume_move")
