class_name SeededRandom
extends RefCounted

## Deterministic 32-bit PRNG matching the original TypeScript generator.
## Returns a Callable so separate generation streams stay independent.

static func create(seed_value: int) -> Callable:
	var state: Array[int] = [seed_value & 0xffffffff]
	return func() -> float:
		state[0] = (state[0] + 0x6d2b79f5) & 0xffffffff
		var t: int = state[0]
		t = _imul(t ^ (t >> 15), t | 1)
		t = (t ^ (t + _imul(t ^ (t >> 7), t | 61))) & 0xffffffff
		return float((t ^ (t >> 14)) & 0xffffffff) / 4294967296.0

static func stream_seed(seed_value: int, stream: String) -> int:
	var h: int = seed_value & 0xffffffff
	for i in range(stream.length()):
		h = _imul(h ^ stream.unicode_at(i), 0x01000193)
	return h if h != 0 else 0x9e3779b9

static func pick(rng: Callable, values: Array) -> Variant:
	if values.is_empty():
		return null
	var index := int(rng.call() * values.size()) % values.size()
	return values[index]

static func shuffled(rng: Callable, values: Array) -> Array:
	var copy := values.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := int(rng.call() * (i + 1)) % (i + 1)
		var tmp = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	return copy

static func _imul(a: int, b: int) -> int:
	return (a * b) & 0xffffffff