extends CanvasLayer
## Prototype HUD: shows the current score (money).

@export var font: Font

@onready var score_label: Label = $MarginContainer/ScoreLabel


func _ready() -> void:
	if font != null:
		score_label.add_theme_font_override("font", font)
		score_label.add_theme_font_size_override("font_size", 32)
		score_label.add_theme_color_override("font_color", Color.WHITE)
		score_label.add_theme_color_override("font_outline_color", Color.BLACK)
		score_label.add_theme_constant_override("outline_size", 6)
	if not GameManager.bounty_changed.is_connected(_on_bounty_changed):
		GameManager.bounty_changed.connect(_on_bounty_changed)
	_refresh(GameManager.bounty)


func _on_bounty_changed(value: int) -> void:
	_refresh(value)


func _refresh(value: int) -> void:
	score_label.text = "SCORE: $%d" % value
