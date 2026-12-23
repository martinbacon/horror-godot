class_name Inventory
extends RefCounted

## Small fixed-slot inventory for key items. Batteries and medkits live
## outside the hotbar as a counter / world stations.

const ITEM_LABELS := {"key": "KEY"}

var capacity: int = GameConfig.INVENTORY_SLOTS
var slots: Array[Dictionary] = []

func _init() -> void:
	for i in range(capacity):
		slots.append({"item_id": "", "count": 0})

func reset() -> void:
	for slot in slots:
		slot["item_id"] = ""
		slot["count"] = 0

func can_add(item_id: String) -> bool:
	for slot in slots:
		if str(slot["item_id"]) == item_id or str(slot["item_id"]) == "":
			return true
	return false

func add(item_id: String, amount: int = 1) -> bool:
	if amount <= 0 or not can_add(item_id):
		return false
	for slot in slots:
		if str(slot["item_id"]) == item_id:
			slot["count"] = int(slot["count"]) + amount
			return true
	for slot in slots:
		if str(slot["item_id"]) == "":
			slot["item_id"] = item_id
			slot["count"] = amount
			return true
	return false

func count(item_id: String) -> int:
	var total := 0
	for slot in slots:
		if str(slot["item_id"]) == item_id:
			total += int(slot["count"])
	return total

func consume(item_id: String, amount: int = 1) -> bool:
	if amount <= 0 or count(item_id) < amount:
		return false
	var remaining := amount
	for slot in slots:
		if str(slot["item_id"]) != item_id or remaining <= 0:
			continue
		var taken := mini(int(slot["count"]), remaining)
		slot["count"] = int(slot["count"]) - taken
		remaining -= taken
		if int(slot["count"]) <= 0:
			slot["item_id"] = ""
			slot["count"] = 0
	return true