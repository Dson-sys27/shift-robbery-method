class_name HighScore
extends RefCounted
## Prototype persistence for the best run (GDD 12.4 / P93).
## The score is the highest money reached in a run, even if it was spent later.

const SAVE_PATH := "user://high_score.cfg"
const SECTION := "best_run"


## Highest money ever reached, or 0 when there is no save file yet.
static func get_best_money() -> int:
	var config := _load()
	return int(config.get_value(SECTION, "money", 0))


## Day in which the best money was reached, or 0 when there is no save file yet.
static func get_best_day() -> int:
	var config := _load()
	return int(config.get_value(SECTION, "day", 0))


## Stores [param money] as the new record when it beats the saved one.
## Returns true when the save file was written.
static func submit(money: int, day: int) -> bool:
	if money <= get_best_money():
		return false
	var config := _load()
	config.set_value(SECTION, "money", money)
	config.set_value(SECTION, "day", maxi(day, 1))
	var err := config.save(SAVE_PATH)
	if err != OK:
		push_warning("HighScore: could not save %s (error %d)." % [SAVE_PATH, err])
	return err == OK


## Loads the save file, returning an empty config when it is missing or broken.
static func _load() -> ConfigFile:
	var config := ConfigFile.new()
	var err := config.load(SAVE_PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_warning("HighScore: could not read %s (error %d)." % [SAVE_PATH, err])
	return config
