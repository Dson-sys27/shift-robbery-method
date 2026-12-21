extends InteractivePref

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D
@onready var p : float = 0.01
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
	# "Que suertudo" triples the win chance for one day (S32).
	if GameManager.has_skill("que_suertudo"):
		win_chance = minf(win_chance * 3.0, 1.0)
	var temp_p = randf()
	if(temp_p < win_chance):
		sprite.play("winner")
		GameManager.bounty += (randi() % 250) * racha
		p = 0.01
		print(str(GameManager.bounty))
	else:
		sprite.play("loser")
		racha += 1
		p += 0.005
	emit_alert()
	await sprite.animation_finished
	sprite.play("off")
	_spinning = false
	if not is_instance_valid(player_node):
		return
	player_node.set("is_moving", false)
	if player_node.has_method("consume_move"):
		player_node.call("consume_move")
