class_name SecuritySchedule
extends RefCounted
## How much security each day has (S43, S60, S61): scales steadily with the
## larger loop-rich 14..36 slot boards so later days demand stealth mastery.
## TODO: amounts per day are not confirmed (P81, P87 / S43, S60, S61).

## 15-day campaign progression; past Day 15 (Endless) difficulty keeps climbing (S63).
const DAYS: Array[Dictionary] = [
	{"guards": 1, "cameras": 0, "detectors": 0},
	{"guards": 1, "cameras": 1, "detectors": 0},
	{"guards": 2, "cameras": 1, "detectors": 1},
	{"guards": 2, "cameras": 2, "detectors": 1},
	{"guards": 2, "cameras": 2, "detectors": 2},
	{"guards": 3, "cameras": 2, "detectors": 2},
	{"guards": 3, "cameras": 3, "detectors": 2},
	{"guards": 3, "cameras": 3, "detectors": 3},
	{"guards": 4, "cameras": 3, "detectors": 3},
	{"guards": 4, "cameras": 4, "detectors": 3},
	{"guards": 4, "cameras": 4, "detectors": 4},
	{"guards": 5, "cameras": 4, "detectors": 4},
	{"guards": 5, "cameras": 5, "detectors": 4},
	{"guards": 5, "cameras": 5, "detectors": 5},
	{"guards": 6, "cameras": 5, "detectors": 5},
]

## Reinforcements punish long heists (GDD 5.1.2): scaled by day to match the
## 15-day campaign and relentlessly tightening in Endless Mode (S46, S61, S63).
const FIRST_REINFORCEMENT_ROUND := 10
const REINFORCEMENT_EVERY_ROUNDS := 4


static func for_day(day: int) -> Dictionary:
	if day <= DAYS.size():
		return DAYS[clampi(day - 1, 0, DAYS.size() - 1)]
	var extra := day - DAYS.size()
	return {
		"guards": mini(6 + int((extra + 1) / 2), 10),
		"cameras": mini(5 + int(extra / 3), 7),
		"detectors": mini(5 + int(extra / 3), 7),
	}


## Round on which the first reinforcement guard enters for [param day].
static func first_reinforcement_round(day: int) -> int:
	if day <= 2:
		return 10
	if day <= 5:
		return 11
	if day <= 15:
		return 12
	return maxi(12 - int((day - 15) / 2), 7)


## Rounds between subsequent reinforcement spawns for [param day].
static func reinforcement_interval(day: int) -> int:
	if day <= 2:
		return 5
	if day >= 19:
		return 3
	return 4


## Rounds left until the next reinforcement; 0 when it arrives this round.
static func rounds_until_reinforcement(round_number: int, day: int = 1) -> int:
	var first := first_reinforcement_round(day)
	if round_number <= first:
		return first - round_number
	return posmod(first - round_number, reinforcement_interval(day))
