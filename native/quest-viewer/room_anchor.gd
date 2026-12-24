extends StaticBody3D

# A room surface discovered by Meta Scene Understanding.  Only horizontal
# surfaces (floor, tables, beds, ...) get a collision shape; the same layer is
# used by the placement/shadow raycast.  Walls and ceilings are ignored so a
# downward ray can never stop on them.
const SURFACE_LAYER := 8
const IGNORED_LABELS := [
	"WALL_FACE", "INVISIBLE_WALL_FACE", "CEILING", "WINDOW_FRAME",
	"DOOR_FRAME", "WALL_ART",
]


func _ready() -> void:
	collision_layer = SURFACE_LAYER
	collision_mask = 0


func setup_scene(entity: OpenXRFbSpatialEntity) -> void:
	collision_mask = 0
	collision_layer = 0
	var labels: PackedStringArray = entity.get_semantic_labels()
	set_meta("semantic_labels", labels)
	print("Room anchor: ", labels)
	for label in labels:
		if str(label).to_upper() in IGNORED_LABELS:
			return
	var shape := entity.create_collision_shape()
	if shape == null:
		return
	add_child(shape)
	collision_layer = SURFACE_LAYER
