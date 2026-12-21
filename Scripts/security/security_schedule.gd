class_name SecuritySchedule
extends RefCounted
## How much security each day has (S43): the first day is free of threats and
## cameras and motion detectors join in later levels (GDD 5.7).
## TODO: amounts per day are not confirmed (P81, P87 / S43).

## One entry per day; days past the last entry reuse it.
const DAYS: Array[Dictionary] = [
	{"guards": 0, "cameras": 0, "detectors": 0},
	{"guards": 1, "cameras": 0, "detectors": 0},
	{"guards": 1, "cameras": 1, "detectors": 0},
	{"guards": 2, "cameras": 2, "detectors": 1},
	{"guards": 2, "cameras": 2, "detectors": 2},
	{"guards": 3, "cameras": 3, "detectors": 3},
	{"guards": 3, "cameras": 3, "detectors": 3},
	{"guards": 4, "cameras": 4, "detectors": 4},
]

## Reinforcements punish long heists (GDD 5.1.2): one guard enters through the
## entrance on this round and again every few rounds, even on day 1.
## TODO: escalation pace is not confirmed (P81 / S46).
const FIRST_REINFORCEMENT_ROUND := 8
const REINFORCEMENT_EVERY_ROUNDS := 4


static func for_day(day: int) -> Dictionary:
	return DAYS[clampi(day - 1, 0, DAYS.size() - 1)]


## Rounds left until the next reinforcement; 0 when it arrives this round.
static func rounds_until_reinforcement(round_number: int) -> int:
	if round_number <= FIRST_REINFORCEMENT_ROUND:
		return FIRST_REINFORCEMENT_ROUND - round_number
	return posmod(FIRST_REINFORCEMENT_ROUND - round_number, REINFORCEMENT_EVERY_ROUNDS)
