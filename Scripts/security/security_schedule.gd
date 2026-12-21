class_name SecuritySchedule
extends RefCounted
## How much security each day has (S43, S60, S61, S64):
## Balatro-style 3-day Antes (Small -> Big -> Boss on days 3, 6, 9, 12, 15)
## plus exponential Endless Antes (Day 16+) that eventually force a loss.
## TODO: amounts per day are not confirmed (P81, P87 / S43, S60, S61, S64).

## 15-day campaign = 5 Antes x 3 blinds (Small, Big, Boss).
const DAYS: Array[Dictionary] = [
	# Ante 1
	{"guards": 1, "cameras": 0, "detectors": 0},  # Day 1 - Small
	{"guards": 1, "cameras": 1, "detectors": 0},  # Day 2 - Big
	{"guards": 2, "cameras": 1, "detectors": 1},  # Day 3 - Boss
	# Ante 2
	{"guards": 2, "cameras": 1, "detectors": 1},  # Day 4 - Small
	{"guards": 2, "cameras": 2, "detectors": 1},  # Day 5 - Big
	{"guards": 3, "cameras": 2, "detectors": 2},  # Day 6 - Boss
	# Ante 3
	{"guards": 3, "cameras": 2, "detectors": 2},  # Day 7 - Small
	{"guards": 3, "cameras": 3, "detectors": 2},  # Day 8 - Big
	{"guards": 4, "cameras": 3, "detectors": 3},  # Day 9 - Boss
	# Ante 4
	{"guards": 4, "cameras": 3, "detectors": 3},  # Day 10 - Small
	{"guards": 4, "cameras": 4, "detectors": 3},  # Day 11 - Big
	{"guards": 5, "cameras": 4, "detectors": 4},  # Day 12 - Boss
	# Ante 5
	{"guards": 5, "cameras": 4, "detectors": 4},  # Day 13 - Small
	{"guards": 5, "cameras": 5, "detectors": 4},  # Day 14 - Big
	{"guards": 6, "cameras": 5, "detectors": 5},  # Day 15 - Final Boss
]

## Reinforcements punish long heists (GDD 5.1.2): scaled by Ante/Boss and
## accelerating relentlessly in Endless Mode (S46, S61, S63, S64).
const FIRST_REINFORCEMENT_ROUND := 10
const REINFORCEMENT_EVERY_ROUNDS := 4


## Balatro-style Ante index (1..5 in campaign, 6+ in Endless).
static func ante_for_day(day: int) -> int:
	return int((maxi(day, 1) - 1) / 3) + 1


## Blind type inside the current 3-day Ante: "SMALL", "BIG", or "BOSS".
static func blind_type(day: int) -> String:
	var pos := posmod(maxi(day, 1) - 1, 3)
	if pos == 0:
		return "SMALL"
	if pos == 1:
		return "BIG"
	return "BOSS"


## True every 3rd day (Days 3, 6, 9, 12, 15, 18, 21, ...).
static func is_boss_day(day: int) -> bool:
	return day >= 3 and day % 3 == 0


## Number of reinforcement guards spawned per wave (double waves from Day 21+).
static func reinforcement_batch_size(day: int) -> int:
	return 2 if day >= 21 else 1


static func for_day(day: int) -> Dictionary:
	if day <= DAYS.size():
		return DAYS[clampi(day - 1, 0, DAYS.size() - 1)]
	var extra_antes := ante_for_day(day) - 5
	var boss_bonus := 1 if is_boss_day(day) else 0
	return {
		"guards": mini(6 + extra_antes * 2 + boss_bonus, 12),
		"cameras": mini(5 + extra_antes + boss_bonus, 9),
		"detectors": mini(5 + extra_antes + boss_bonus, 9),
	}


## Round on which the first reinforcement guard enters for [param day].
static func first_reinforcement_round(day: int) -> int:
	var ante := ante_for_day(day)
	var boss_shift := -1 if is_boss_day(day) else 0
	if ante <= 2:
		return 11 + boss_shift
	if ante <= 5:
		return 12 + boss_shift
	var extra_antes := ante - 5
	return maxi(10 - (extra_antes - 1) * 2 + boss_shift, 5)


## Rounds between subsequent reinforcement spawns for [param day].
static func reinforcement_interval(day: int) -> int:
	var ante := ante_for_day(day)
	if ante == 1:
		return 5
	if ante <= 5:
		return 4
	if ante == 6:
		return 3
	return 2


## Rounds left until the next reinforcement; 0 when it arrives this round.
static func rounds_until_reinforcement(round_number: int, day: int = 1) -> int:
	var first := first_reinforcement_round(day)
	if round_number <= first:
		return first - round_number
	return posmod(first - round_number, reinforcement_interval(day))
