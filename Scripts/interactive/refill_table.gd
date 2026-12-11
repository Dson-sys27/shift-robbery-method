extends InteractivePref
## Vending machine (refill table). Using it with E spends the whole player turn.

@onready var drink: TileMapLayer = $drink
@onready var particle_system: GPUParticles2D = $GPUParticles2D
@onready var used: bool = false


func _ready() -> void:
	super()


## Called by GameManager when the player presses E inside this room.
func interact() -> void:
	if used or not GameManager.is_player_turn():
		return
	drink.visible = false
	particle_system.emitting = true
	used = true
	emit_alert()
	# Using the vending machine consumes the whole turn, like a full move round.
	GameManager.end_player_turn()
