extends Node
## Autoload that owns the current run and drives the phase flow (GDD 4.1):
## SEARCH -> HEIST -> INVEST -> next day, until the last day.
## Phase scenes only call advance(), fail_run() or spend(); they never change scenes themselves.

signal phase_changed(phase: Phase)
signal money_changed(money: int)

enum Phase { MENU, SEARCH, HEIST, INVEST, GAME_OVER, RUN_END }

const MIN_DAYS := 15
const MAX_DAYS := 15
const TARGET_DAYS := 15
const PLACEHOLDER := "res://Scenes/phases/phase_placeholder.tscn"
const MAIN_MENU := "res://Scenes/phases/main_menu.tscn"
const MAIN_LEVEL := "res://Scenes/main.tscn"
const INVEST_SCENE := "res://Scenes/phases/invest_phase.tscn"
const GAME_OVER_SCENE := "res://Scenes/phases/game_over.tscn"
const RUN_END_SCENE := "res://Scenes/phases/run_end.tscn"

## Scene shown for each phase. Replace a placeholder entry when its real scene exists.
const PHASE_SCENES := {
	Phase.MENU: MAIN_MENU,
	Phase.SEARCH: MAIN_LEVEL,
	Phase.HEIST: MAIN_LEVEL,
	Phase.INVEST: INVEST_SCENE,
	Phase.GAME_OVER: GAME_OVER_SCENE,
	Phase.RUN_END: RUN_END_SCENE,
}

var phase := Phase.MENU
var day := 0
var total_days := 0
var endless_mode := false
var run_seed := 0
## Log of the heist in progress; reset at the start of every day.
var run_log := RunLog.new()
var money := 0:
	set(value):
		money = value
		money_changed.emit(money)


## Starts a new run. Pass a seed to reproduce a run; 0 picks a random one.
func start_run(new_seed := 0) -> void:
	run_seed = new_seed if new_seed != 0 else randi()
	seed(run_seed)
	total_days = TARGET_DAYS
	endless_mode = false
	day = 1
	money = 0
	_begin_day()


## Moves to the next phase of the loop.
func advance() -> void:
	match phase:
		Phase.SEARCH:
			_set_phase(Phase.HEIST)
		Phase.HEIST:
			# Player reached an exit. Apply security error percentage penalty (S63).
			if run_log.is_success():
				money += run_log.net_stolen_value()
			if not endless_mode and total_days > 0 and day >= total_days:
				_set_phase(Phase.RUN_END)
			else:
				_set_phase(Phase.INVEST)
		Phase.INVEST:
			if not endless_mode and total_days > 0 and day >= total_days:
				_set_phase(Phase.RUN_END)
			else:
				day += 1
				_begin_day()
		Phase.GAME_OVER, Phase.RUN_END:
			_set_phase(Phase.MENU)


## Continues a victorious 15-day run into Endless Mode via the Black Market (S63).
func continue_endless() -> void:
	endless_mode = true
	_set_phase(Phase.INVEST)


## Player was captured: the run is lost (GDD 4.4).
func fail_run() -> void:
	_set_phase(Phase.GAME_OVER)


## Abandons an active run or returns from an end screen to the Main Menu.
func return_to_menu() -> void:
	_set_phase(Phase.MENU)


## Spends money in the Invest phase. Returns false if there is not enough.
func spend(amount: int) -> bool:
	if amount > money:
		return false
	money -= amount
	return true


func _begin_day() -> void:
	run_log = RunLog.new()
	_set_phase(Phase.SEARCH)


func _set_phase(new_phase: Phase) -> void:
	phase = new_phase
	phase_changed.emit(phase)
	var target_scene: String = PHASE_SCENES[phase]
	var current := get_tree().current_scene
	# Keep main.tscn loaded across SEARCH -> HEIST so the generated map is not rebuilt.
	if target_scene == MAIN_LEVEL and current != null and current.scene_file_path == target_scene:
		return
	get_tree().change_scene_to_file.call_deferred(target_scene)
