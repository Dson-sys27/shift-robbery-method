extends InteractivePref

@onready var sprite : AnimatedSprite2D = $AnimatedSprite2D
@onready var p : float = 0.01
@onready var racha : int = 0

func _ready() -> void:
	super()
	sprite.play("off")


## Called by GameManager when the player presses E inside this room.
func interact() -> void:
	if not GameManager.is_player_turn():
		return
	var temp_p = randf()
	if(temp_p < p):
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
