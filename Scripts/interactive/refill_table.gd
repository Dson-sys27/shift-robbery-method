extends InteractivePref

@onready var drink : TileMapLayer = $drink
@onready var particle_system : GPUParticles2D = $GPUParticles2D
@onready var used : bool = false
func _ready() -> void:
	super()
	
func _input(event: InputEvent) -> void:
	if(Input.is_action_just_pressed("e_interact")):
		if(player_in_range() and not used):
			drink.visible = false
			particle_system.emitting = true
			used = true
			emit_alert()
