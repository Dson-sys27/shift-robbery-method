class_name CasinoDecor
extends Node2D
## Purely visual casino furniture prop placed in procedural rooms to add visual
## variety without blocking guide-to-guide movement (S55).

@onready var _sprite: Sprite2D = $Sprite2D


func setup(tex: Texture2D, sprite_offset: Vector2 = Vector2.ZERO, sprite_scale: float = 0.5, flip: bool = false) -> void:
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		return
	_sprite.texture = tex
	_sprite.position = sprite_offset
	_sprite.scale = Vector2(sprite_scale, sprite_scale)
	_sprite.flip_h = flip
