class_name RunLog
extends Resource
## Record of a single heist: loot taken and errors committed.
## Filled during HEIST and evaluated when the player escapes (GDD 5.1.3).

## Errors in commit order. Each entry: { "id": StringName, "weight": float }.
@export var errors: Array[Dictionary] = []
## Total value of the loot taken during the heist.
@export var stolen_value := 0
## Bonus added to the High-Alert instant-bust threshold (Ghost Alias upgrade, S66).
@export var alert_threshold_bonus: float = 0.0
## Multiplier applied to security error loot penalties (0.5 with Ghost Alias, S66).
@export var penalty_multiplier: float = 1.0

const PENALTY_PER_WEIGHT: float = 0.05  # 5% loot penalty per 1.0 error weight (S63)
const MAX_PENALTY_RATIO: float = 0.35   # Hard cap at 35% so escaping always pays out


## Error weight at which a guard stepping into the player's zone captures instantly (S64).
## Tightens in Endless Mode like Balatro's late Antes.
static func high_alert_threshold(day: int) -> float:
	if day >= 21:
		return 1.0
	if day >= 16:
		return 2.0
	return 3.0


## Effective High-Alert threshold for this heist including run-permanent bonuses (S66).
func effective_high_alert_threshold(day: int = 1) -> float:
	return high_alert_threshold(day) + alert_threshold_bonus


## Whether accumulated errors have pushed security into High Alert for [param day] (S64, S66).
func is_high_alert(day: int = 1) -> bool:
	return total_error_weight() >= effective_high_alert_threshold(day)


func add_error(id: StringName, weight: float) -> void:
	errors.append({"id": id, "weight": weight})


func add_loot(value: int) -> void:
	stolen_value += value


func total_error_weight() -> float:
	var total := 0.0
	for e in errors:
		total += e.weight
	return total


## Percentage ratio (0.0..MAX_PENALTY_RATIO) deducted from heist loot due to errors (S63, S66).
func error_penalty_ratio() -> float:
	return minf(total_error_weight() * PENALTY_PER_WEIGHT * penalty_multiplier, MAX_PENALTY_RATIO * penalty_multiplier)


## Rounded integer percentage (0..35) shown on result screens.
func error_penalty_percent() -> int:
	return int(round(error_penalty_ratio() * 100.0))


## Exact dollar deduction caused by security errors.
func error_penalty_amount() -> int:
	return int(round(float(stolen_value) * error_penalty_ratio()))


## Net heist loot banked after subtracting the security error penalty.
func net_stolen_value() -> int:
	return maxi(stolen_value - error_penalty_amount(), 0)


## Whether the heist counts as a success.
## TODO: success threshold is not defined in the GDD yet (P82, P83).
func is_success() -> bool:
	return true  # S2
