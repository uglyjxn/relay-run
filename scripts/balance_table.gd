class_name BalanceTable
extends Resource
## One table of tunable game data, stored as a .tres file in res://data/.
## Open the file in the Godot inspector (or any text editor) to tune values.
## Balance (scripts/balance.gd) loads every table at startup; no combat code holds numbers.

@export_multiline var notes: String = ""
@export var data: Dictionary = {}
