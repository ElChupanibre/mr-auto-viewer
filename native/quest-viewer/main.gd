extends "res://addons/common/start_xr.gd"

# Native Quest viewer.
# Startup: floor calibration (visible grid + buttons). After that, left stick click opens
# the in-view menu: cars, palette, doors, scale presets, calibration/reset/close.
# Shortcuts: right A/X — next colour; right B/Y — next scale; left A/X — next car;
# left B/Y — place the car in front again.
# Left stick — move the car on the floor (constant speed, independent of scale);
# right stick — rotate it; each grip grabs the car the hand touches: one hand
# carries and rotates it in every plane, two grips on one car pinch-scale it.
# Triggers click buttons and plates but never move a car.
# Scale is menu presets plus a per-hand pinch scale kept per slot.
# Appearance extras (main menu row): headlights, window tint, chrome delete,
# environment brightness, colour A/B compare, showroom turntable. The paint
# panel adds full-look packages (colour + finish + tint + chrome + lights).

var cars: Array = [
	{"name": "Chrysler 300C SRT8", "short": "300C", "file": "res://models/chry300.glb", "length": 4.999, "width": 1.882, "height": 1.471, "wheelbase": 3.048, "cockpit_eye": Vector3(-0.36, 1.08, 0.16), "cockpit_wheel": Vector3(-0.41, 0.80, -0.42), "cockpit_wheel_radius": 0.17, "cockpit_wheel_style": "round"},
	{"name": "Chrysler 300C SRT8 (GL)", "short": "GL", "file": "res://models/chry300gl.glb", "length": 4.999, "width": 1.882, "height": 1.471, "wheelbase": 3.048, "cockpit_eye": Vector3(-0.36, 1.08, 0.16), "cockpit_wheel": Vector3(-0.39, 0.82, -0.34), "cockpit_wheel_radius": 0.17, "cockpit_wheel_style": "round"},
	{"name": "Mercedes-AMG CLK63 (W209)", "short": "CLK63", "file": "res://models/clk63.glb", "length": 4.638, "width": 1.740, "height": 1.405, "wheelbase": 2.715, "cockpit_eye": Vector3(-0.34, 1.05, 0.12), "cockpit_wheel": Vector3(-0.34, 0.96, -0.38), "cockpit_wheel_radius": 0.16, "cockpit_wheel_style": "round"},
	{"name": "Lada Granta FL", "short": "Granta", "file": "res://models/granta.glb", "length": 4.268, "width": 1.700, "height": 1.500, "wheelbase": 2.476, "cockpit_eye": Vector3(-0.35, 1.06, 0.14), "cockpit_wheel": Vector3(-0.33, 0.87, -0.44), "cockpit_wheel_radius": 0.17, "cockpit_wheel_style": "round"},
	{"name": "Dodge Magnum SRT8", "short": "Magnum", "file": "res://models/magnum.glb", "length": 5.021, "width": 1.882, "height": 1.481, "wheelbase": 3.048, "cockpit_eye": Vector3(-0.36, 1.09, 0.15), "cockpit_wheel": Vector3(-0.37, 0.98, -0.35), "cockpit_wheel_radius": 0.18, "cockpit_wheel_style": "round"},
	{"name": "Kawasaki Ninja H2R", "short": "H2R", "file": "res://models/ninjah2.glb", "length": 2.07, "width": 0.77, "height": 1.16, "wheelbase": 1.45, "cockpit_eye": Vector3(0.0, 1.05, 0.0), "cockpit_wheel": Vector3.ZERO, "cockpit_wheel_radius": 0.0, "cockpit_wheel_style": "none"},
	{"name": "Ferrari 248 F1", "short": "F248", "file": "res://models/f248.glb", "length": 4.545, "width": 1.796, "height": 0.959, "wheelbase": 3.05, "cockpit_eye": Vector3(0.0, 0.67, 0.0), "cockpit_wheel": Vector3(0.0, 0.54, -0.34), "cockpit_wheel_radius": 0.14, "cockpit_wheel_style": "f1"},
]

var saturation_levels: Array = [0.0, 0.25, 0.5, 0.75, 1.0]
var saturation_labels: Array = ["0%", "25%", "50%", "75%", "100%"]
var finish_labels: Array = ["Заводской", "Глянец", "Металлик", "Кэнди", "Перламутр", "Мат"]
var finish_metalness: Array = [0.65, 0.15, 0.92, 0.95, 0.48, 0.0]
var finish_roughness: Array = [0.24, 0.045, 0.15, 0.055, 0.18, 0.85]
var finish_clearcoat: Array = [0.35, 1.0, 0.55, 1.0, 0.85, 0.0]
var finish_clearcoat_roughness: Array = [0.10, 0.02, 0.05, 0.012, 0.045, 0.35]
var finish_rim: Array = [0.0, 0.0, 0.0, 0.7, 0.45, 0.0]
var finish_rim_tint: Array = [0.5, 0.5, 0.5, 0.18, 0.25, 0.5]
var finish_flake: Array = [0.06, 0.015, 0.16, 0.11, 0.05, 0.0]

# Curated deep paints (name, colour, finish index). The wheel below can make any
# other shade, including arbitrarily dark and saturated ones.
var paint_presets: Array = [
	{"name": "Dark Candy", "color": Color(0.32, 0.018, 0.056), "finish": 3},
	{"name": "Candy Red", "color": Color(0.62, 0.01, 0.035), "finish": 3},
	{"name": "Pearl White", "color": Color(0.86, 0.84, 0.79), "finish": 4},
	{"name": "Emerald", "color": Color(0.008, 0.24, 0.14), "finish": 3},
	{"name": "Midnight", "color": Color(0.01, 0.035, 0.13), "finish": 3},
]

var custom_color_enabled := false
var custom_hue := 0.965
var custom_sat := 0.9
var custom_value := 0.34
var paint_color_name := "Пресет"

var paint_root: Node3D
var paint_buttons: Array = []
var paint_finish_buttons: Array = []
var paint_preset_buttons: Array = []
var paint_finish_highlight: MeshInstance3D
var paint_color_preview_mat: StandardMaterial3D
var paint_name_label: Label3D
var paint_wheel_marker: MeshInstance3D
var paint_value_marker: MeshInstance3D
var paint_value_mat: ShaderMaterial
var paint_wheel_center := Vector2(-0.27, 0.10)
var paint_wheel_radius := 0.11
var paint_value_center := Vector2(0.24, 0.045)
var paint_value_width := 0.30
var desktop_preview_yaw := 0.0
var desktop_env_energy := 1.5

const STUDIO_ENV_PATH := "res://textures/paint_studio_env.png"
const HDR_STUDIO_ENV_PATH := "res://textures/studio_small_09_1k.hdr"
const FLAKE_NORMAL_PATH := "res://textures/car_paint_flakes_normal.png"
# Real studio HDRI (Poly Haven Studio Small 09, CC0, 1K) is enabled. The test
# micro-flake normal map produced a hail-damaged look in the headset, so it is
# disabled by default; --preview-flakes can still exercise it for experiments.
# --preview-no-hdri keeps the old synthetic panorama available for comparison.
var use_hdri_studio := true
var use_flake_normal := false

var colors: Array = [
	Color8(109, 15, 22),
	Color8(193, 18, 31),
	Color8(238, 240, 242),
	Color8(11, 11, 13),
	Color8(169, 173, 180),
	Color8(20, 70, 160),
	Color8(29, 107, 58),
	Color8(232, 176, 30),
	Color8(217, 98, 26),
	Color8(75, 42, 122),
	Color8(90, 95, 102),
]
var color_labels: Array = [
	"Бордовый", "Красный", "Белый", "Чёрный", "Серебристый", "Синий",
	"Зелёный", "Жёлтый", "Оранжевый", "Фиолетовый", "Серый",
]

var scale_labels: Array = ["1:1", "1:2", "1:5", "1:10", "1:18"]
var scale_factors: Array = [1.0, 0.5, 0.2, 0.1, 1.0 / 18.0]

var car_index := 0
var color_index := 0
var scale_index := 0
var saturation_index := 4
var car_length := 0.0
var car_base_offset := Vector3.ZERO
var drive_mode := false
var engine_running := false
var drive_speed := 0.0
var engine_player: AudioStreamPlayer3D
var audio_listener: AudioListener3D
var start_stop_label: Label3D
var engine_rev := 0.0
var limiter_time := 0.0
var limiter_active := false
var tire_smoke_nodes: Array = []
var launch_smoke_time := 0.0
var preview_drive_throttle := -1.0
var preview_drive_brake := -1.0
var preview_drive_steer := 0.0
var preview_drive_pulse := -1.0
var preview_drive_reverse_after := -1.0
var preview_race_elapsed := 0.0
var preview_race_log := false
var preview_hide_body_material := ""
var preview_hide_cockpit_wheel := false
var preview_no_cockpit := false
var preview_camera_pitch := -12.0
var preview_handbrake := false
var vr_room_enabled := false
var vr_toggle_label: Label3D
var vr_room_root: Node3D
var vr_room_walls: StaticBody3D
var fade_overlay: MeshInstance3D
var fade_material: StandardMaterial3D
var transition_active := false
var transition_to_vr := false
var transition_elapsed := 0.0
var transition_mid_done := false
const TRANSITION_FADE_OUT := 0.22
const TRANSITION_HOLD := 0.06
const TRANSITION_FADE_IN := 0.28
var race_body: VehicleBody3D
var race_wheels: Array = []
var race_ground: StaticBody3D
var race_steer_current := 0.0
var race_visual_from := Transform3D.IDENTITY
var race_visual_to := Transform3D.IDENTITY
var race_visual_primed := false
var cockpit_view := true
var cockpit_camera_active := false
var cockpit_head_reference := Basis.IDENTITY
var race_origin_saved := false
var race_origin_transform := Transform3D.IDENTITY
var race_saved_world_scale := 1.0
var race_camera_near := -1.0
var cockpit_wheel_pivot: Node3D
var cockpit_split_restores: Array = []
var cockpit_split_nodes: Array = []
var race_props_root: Node3D
var race_ramp_regions: Array = []
var vr_track_samples: Array = []
var vr_track_start := Vector3.ZERO
var vr_track_start_tangent := Vector3(0.0, 0.0, -1.0)
var race_visual_offset := 0.05
var race_saved_scale_index := 0
var race_saved_hand_scale := 1.0
var race_saved_transform := Transform3D.IDENTITY
var race_hidden_slots: Array = []
const RACE_SCALE_INDEX := 3
const RACE_SCALE := 0.1
const RACE_MASS := 2.2
const RACE_LAYER := 16
const RACE_GROUND_LAYER := 8
const RACE_CONE_LAYER := 4
const RACE_TRACK_WIDTH := 0.75
var door_nodes: Array = []
var doors_open := false
var hood_nodes: Array = []
var hood_open := false
var trunk_nodes: Array = []
var trunk_open := false
# Per-hand car holds: side -> {"slot", "ctrl_tf", "car_tf"}. A grip press takes
# the car the hand touches; one hold carries and rotates it, two holds on the
# same car pinch-scale it. grip_press_pos remembers where each grip went down
# so a tap (click) is told apart from a hold (drag).
var grab_offsets: Dictionary = {}
var two_hand_grab: Dictionary = {}
var grip_press_pos: Dictionary = {}
# Per-slot pinch scale from two hands, kept apart from the menu scale preset.
var hand_scale := 1.0
const HAND_GRAB_MARGIN := 0.3
var wheel_nodes: Array = []

const DOOR_ANGLES := {
	"door_dside_f": -1.05,
	"door_pside_f": 1.05,
	"door_dside_r": -0.95,
	"door_pside_r": 0.95,
}
# Local X rotation around the hinge, in radians (verified against the geometry:
# positive raises the bonnet, negative raises the boot lid).
const HOOD_OPEN_ANGLE := 1.10
const TRUNK_OPEN_ANGLE := -1.00
# Manual floor movement is deliberately independent of the chosen model scale.
const MANUAL_MOVE_SPEED := 1.6
# The calibration plane is virtual: it can be lifted to a table or shelf.
const FLOOR_MIN_Y := -0.5
const FLOOR_MAX_Y := 3.0
const TABLE_HEIGHT := 0.75
# Driving is independent of scale too; these are the values previously used at 1:1.
const DRIVE_MAX_FORWARD := 12.0
const DRIVE_MAX_REVERSE := 4.0
const DRIVE_ACCEL := 4.0
const DRIVE_REVERSE_ACCEL := 2.5
const DRIVE_BRAKE_DECEL := 8.0
const DRIVE_DRAG := 1.2
const DRIVE_STOP_DECEL := 20.0
const DRIVE_HANDBRAKE_DECEL := 35.0
const MAX_WHEEL_STEER_ANGLE := 0.55
# Arcade RC-car tuning for the 1:10 race model. Distances are in metres of the
# scaled car; forces are in engine units of VehicleWheel3D (tuned by preview).
const RACE_ENGINE_FORCE := 2.8
const RACE_REVERSE_FORCE := 1.8
const RACE_BRAKE_FORCE := 1.0
const RACE_HANDBRAKE_FORCE := 2.5
const RACE_FORWARD_REVERSE_BRAKE_MULT := 1.8
const RACE_HANDBRAKE_ENGINE_MULT := 2.4
const RACE_DONUT_FORCE := 8.0
const RACE_DONUT_TORQUE := 1.20
const RACE_COCKPIT_AUDIO_DB := -5.0
const RACE_STEER_ANGLE := 0.52
const RACE_STEER_RATE := 2.0
const RACE_GRIP_FRONT := 5.5
const RACE_GRIP_REAR := 1.8
const RACE_MAX_SPEED_FOR_AUDIO := 2.8
const RACE_DAMPING_COMPRESSION := 0.75
const RACE_DAMPING_RELAXATION := 0.85
const ENGINE_SAMPLE_PATH := "res://audio/engine_v8.wav"
const DEVELOPER_TELEGRAM := "@El_Chupan1bre"
const DEVELOPER_URL := "https://t.me/El_Chupan1bre"
const PART_HIT_LAYER := 2
const POINTER_RANGE := 10.0
# Lower/slower V8 playback: previously 0.50 + 2.50 * rev, which was too high.
const ENGINE_PITCH_IDLE := 0.26
const ENGINE_PITCH_RANGE := 1.50
var car_root: Node3D
var car_fit: Node3D
var car_model: Node3D
var paint_materials: Array[BaseMaterial3D] = []
var paint_shader_mat: ShaderMaterial
var paint_surface_found := false
const PAINT_SHADER_PATH := "res://shaders/car_paint.gdshader"
var hint_label: Label3D
var place_pending := true
var frames_since_load := 0
var desktop_preview := false
var calibration_mode := false
var floor_y := 0.0
var floor_mode := "floor"
var floor_saved_height := 0.0
var table_saved_height := TABLE_HEIGHT
var physics_mode := false
var physics_toggle_label: Label3D
var car_plate_mode := 0
var data_button_label: Label3D
var calibration_root: Node3D
var calibration_buttons: Array[StaticBody3D] = []
var floor_grid: MeshInstance3D
var recenter_countdown := 3

# In-headset palette (camera-attached) and controller pointers.
var palette_root: Node3D
var swatch_buttons: Array[StaticBody3D] = []
var scale_buttons: Array[StaticBody3D] = []
var car_buttons: Array[StaticBody3D] = []
var sat_buttons: Array[StaticBody3D] = []
var menu_buttons: Array[StaticBody3D] = []
var swatch_highlight: MeshInstance3D
var scale_highlight: MeshInstance3D
var car_highlight: MeshInstance3D
var active_car_buttons: Array[StaticBody3D] = []
var active_car_labels: Array = []
var active_highlight: MeshInstance3D
var sat_highlight: MeshInstance3D
var menu_open := false
var menu_forced := false
var menu_mode := "main"
var menu_anchor := Vector3(0.0, -0.08, -1.0)
var menu_eye_anchor_pending := true
const WRIST_MENU_OFFSET := Vector3(0.0, 0.03, 0.08)
var menu_detached := false
var menu_world_anchor: Node3D
var menu_pin_button: StaticBody3D
var menu_pin_label: Label3D
var menu_drag_side := ""
var menu_drag_ctrl_start := Transform3D.IDENTITY
var menu_drag_anchor_start_tf := Transform3D.IDENTITY
# Sub-page with the appearance feature toggles.
var feat_root: Node3D
var feat_buttons: Array[StaticBody3D] = []
var pegboard_material_cache: Dictionary = {}

# Native tuning (only cars with a converted mods GLB / manifest have entries here).
var tuning_groups: Array = []
var tuning_selection: Array = []
var tuning_group_index := 0
var tuning_base_parts: Dictionary = {}
var tuning_mod_parts: Dictionary = {}
var mods_root: Node3D
var tuning_root: Node3D
var tuning_title: Label3D
var tuning_buttons: Array[StaticBody3D] = []
var tune_option_buttons: Array[StaticBody3D] = []
var tune_option_labels: Array[Label3D] = []
var tune_prev_button: StaticBody3D
var tune_next_button: StaticBody3D
var tune_back_button: StaticBody3D
var tune_highlight: MeshInstance3D
var left_ray: RayCast3D
var right_ray: RayCast3D
var left_beam: MeshInstance3D
var right_beam: MeshInstance3D
var action_buttons: Array = []
var body_action_button: StaticBody3D
var body_root: Node3D
var body_buttons: Array = []
var body_doors_button: StaticBody3D
var body_hood_button: StaticBody3D
var body_trunk_button: StaticBody3D
var body_doors_label: Label3D
var body_hood_label: Label3D
var body_trunk_label: Label3D
var finish_index := 0

# Soft contact shadow per slot and the optional camera-attached data card.
var shadow_material: StandardMaterial3D
var shadow_texture: Texture2D
var info_root: Node3D
var info_title_label: Label3D
var info_body_label: Label3D
var info_swatch_mat: StandardMaterial3D
var info_enabled := false

# Appearance extras (main menu row + paint panel packages).
var headlights_on := false
var headlight_materials: Array[BaseMaterial3D] = []
const HEADLIGHT_EMISSION_ON := 6.0
# Model-space Z ahead of which an emissive surface counts as a headlight.
const HEADLIGHT_FRONT_Z := -0.9
const LIGHT_NAME_EXCLUDES := ["interior", "button", "display", "screen", "cluster", "dial", "stars", "raptor", "gauges", "redblue", "symbols"]
var tint_index := 0
var tint_labels: Array = ["нет", "лёгк", "тёмн", "лимо"]
var glass_materials: Array[BaseMaterial3D] = []
var glass_base: Dictionary = {}
const TINT_DARKEN := [1.0, 0.55, 0.22, 0.07]
const TINT_ALPHA := [0.0, 0.55, 0.80, 0.95]
var chrome_deleted := false
var chrome_materials: Array[BaseMaterial3D] = []
var chrome_base: Dictionary = {}
const CHROME_DELETED_COLOR := Color(0.020, 0.020, 0.024)
const CHROME_DELETED_METALLIC := 0.10
const CHROME_DELETED_ROUGHNESS := 0.30
var env_energy_index := 2
var env_energies: Array = [0.6, 1.0, 1.5, 2.2]
var env_sky_mat: PanoramaSkyMaterial
var env_world: WorldEnvironment
var env_sun: DirectionalLight3D
var env_fill: DirectionalLight3D
var ab_a: Dictionary = {}
var ab_b: Dictionary = {}
var ab_show_b := false
var turntable_on := false
const TURNTABLE_SPEED := 0.45
var feature_labels: Dictionary = {}
var paint_packages: Array = [
	{"name": "Стелс", "color": Color(0.030, 0.030, 0.035), "finish": 5, "tint": 3, "chrome": true, "lights": false},
	{"name": "Шоу", "color": Color(0.62, 0.01, 0.035), "finish": 3, "tint": 0, "chrome": false, "lights": true},
	{"name": "Хром-люкс", "color": Color(0.76, 0.77, 0.79), "finish": 4, "tint": 1, "chrome": false, "lights": true},
	{"name": "Ночной", "color": Color(0.012, 0.04, 0.14), "finish": 3, "tint": 2, "chrome": true, "lights": true},
]
var interior_materials: Array = []
var interior_originals: Dictionary = {}
var interior_index := 0
var interior_presets: Array = [
	{"name": "Завод", "color": null},
	{"name": "Чёрный", "color": Color(0.045, 0.045, 0.05)},
	{"name": "Бежевый", "color": Color(0.72, 0.65, 0.52)},
	{"name": "Коричневый", "color": Color(0.30, 0.17, 0.10)},
	{"name": "Красный", "color": Color(0.40, 0.04, 0.06)},
]
# Material-name keywords that mark cabin trim across the car models.
const INTERIOR_NAME_KEYS := ["interior", "leather", "carpet", "cloth", "fabric", "weave", "grain", "stitch", "alcantara", "suede", "velvet"]

# Multi-car showroom: every spawned car is a "slot" with its own materials,
# settings state, a quick panel floating above the roof and a spline leader
# line tying the panel to the car it configures.
var cars_container: Node3D
var car_slots: Array = []
var selected_slot: Dictionary = {}

const MAX_CARS := 5
const CAR_PANEL_LIFT := 2.0
const CAR_ROW_GAP := 0.8
var spawn_row_ready := false
var spawn_row_origin := Vector3.ZERO
var spawn_row_forward := Vector3.FORWARD
var spawn_row_right := Vector3.RIGHT
var spawn_row_yaw := 0.0
var spawn_root: Node3D
var spawn_buttons: Array = []
var panel_drag_side := ""
var panel_drag_slot: Dictionary = {}
var panel_drag_ctrl_start := Transform3D.IDENTITY
var panel_drag_panel_start_tf := Transform3D.IDENTITY

@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var left_controller: XRController3D = $XROrigin3D/LeftController
@onready var right_controller: XRController3D = $XROrigin3D/RightController


func _ready() -> void:
	var xr := XRServer.find_interface("OpenXR")
	if not OS.has_feature("mobile") and (xr == null or not xr.is_initialized()):
		_start_desktop_preview()
		return
	super._ready()
	if xr_interface == null or not xr_interface.is_initialized():
		return
	focus_lost.connect(_on_focus_lost)
	focus_gained.connect(_on_focus_gained)
	_setup_passthrough()
	cars_container = Node3D.new()
	cars_container.name = "CarsContainer"
	add_child(cars_container)
	left_controller.button_pressed.connect(_on_button_pressed.bind("left"))
	right_controller.button_pressed.connect(_on_button_pressed.bind("right"))
	_setup_rays()
	_create_hint()
	_build_palette()
	_build_paint_ui()
	_build_body_ui()
	_build_features_ui()
	_build_spawn_ui()
	_build_info_ui()
	_build_tuning_ui()
	_build_calibration_ui()
	_apply_menu_overlay()
	# GUI живёт в мире: граб вращает и двигает, триггер сдвигает.
	_set_menu_detached(true)
	_load_car(0)
	_enter_calibration()


func _make_paint_sky() -> Sky:
	var sky := Sky.new()
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = load(HDR_STUDIO_ENV_PATH if use_hdri_studio else STUDIO_ENV_PATH)
	mat.energy_multiplier = desktop_env_energy
	env_sky_mat = mat
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_1024 if use_hdri_studio else Sky.RADIANCE_SIZE_512
	return sky


func _setup_passthrough() -> void:
	get_viewport().transparent_bg = true
	xr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.92, 1.0)
	env.ambient_light_energy = 1.0
	env.sky = _make_paint_sky()
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	env_world = world_env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.3
	add_child(sun)
	env_sun = sun

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 140, 0)
	fill.light_energy = 0.45
	add_child(fill)
	env_fill = fill


func _start_desktop_preview() -> void:
	desktop_preview = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preview-env-energy="):
			desktop_env_energy = float(arg.trim_prefix("--preview-env-energy="))
		elif arg == "--preview-hdri":
			use_hdri_studio = true
		elif arg == "--preview-flakes":
			use_flake_normal = true
		elif arg == "--preview-no-hdri":
			use_hdri_studio = false
		elif arg == "--preview-no-flakes":
			use_flake_normal = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.09, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.92, 1.0)
	env.ambient_light_energy = 1.0
	env.sky = _make_paint_sky()
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	env_world = world_env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.3
	add_child(sun)
	env_sun = sun
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 140, 0)
	fill.light_energy = 0.45
	add_child(fill)
	env_fill = fill

	$XROrigin3D.position = Vector3(0, 1.6, 0)
	camera.current = true
	camera.rotation_degrees = Vector3(preview_camera_pitch, 0, 0)

	var car_to_load := 0
	var preview_color := -1
	var preview_scale := -1
	var preview_saturation := -1
	var preview_finish := -1
	var preview_paint := false
	var preview_paint_preset := -1
	var preview_custom_hue := -1.0
	var preview_custom_sat := -1.0
	var preview_custom_val := -1.0
	var preview_calibrate := false
	var preview_hide_menu := false
	var preview_tuning := false
	var preview_features := false
	var preview_garage := false
	var preview_tune_group := 0
	var preview_tune_option := -1
	var preview_drive := false
	var preview_drive_menu := false
	var preview_doors := false
	var preview_hood := false
	var preview_trunk := false
	var preview_body := false
	var preview_deselect := false
	var preview_spawn := 1
	var preview_info := false
	var preview_physics := false
	var preview_fall := false
	var preview_vr := false
	var preview_vr_toggle := false
	var preview_race_stop := false
	var preview_wait := 0.0
	var shot_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preview-car="):
			car_to_load = int(arg.trim_prefix("--preview-car="))
		elif arg.begins_with("--preview-color="):
			preview_color = int(arg.trim_prefix("--preview-color="))
		elif arg.begins_with("--preview-scale="):
			preview_scale = int(arg.trim_prefix("--preview-scale="))
		elif arg.begins_with("--preview-saturation="):
			preview_saturation = int(arg.trim_prefix("--preview-saturation="))
		elif arg.begins_with("--preview-finish="):
			preview_finish = int(arg.trim_prefix("--preview-finish="))
		elif arg == "--preview-paint":
			preview_paint = true
		elif arg.begins_with("--preview-paint-preset="):
			preview_paint_preset = int(arg.trim_prefix("--preview-paint-preset="))
		elif arg.begins_with("--preview-hue="):
			preview_custom_hue = float(arg.trim_prefix("--preview-hue="))
		elif arg.begins_with("--preview-color-sat="):
			preview_custom_sat = float(arg.trim_prefix("--preview-color-sat="))
		elif arg.begins_with("--preview-val="):
			preview_custom_val = float(arg.trim_prefix("--preview-val="))
		elif arg == "--preview-calibrate":
			preview_calibrate = true
		elif arg == "--preview-hide-menu":
			preview_hide_menu = true
		elif arg == "--preview-tuning":
			preview_tuning = true
		elif arg == "--preview-features":
			preview_features = true
		elif arg == "--preview-garage":
			preview_garage = true
		elif arg == "--preview-drive":
			preview_drive = true
		elif arg == "--preview-drive-menu":
			preview_drive_menu = true
		elif arg == "--preview-no-cockpit":
			preview_no_cockpit = true
		elif arg == "--preview-handbrake":
			preview_handbrake = true
		elif arg.begins_with("--preview-drive-steer="):
			preview_drive_steer = float(arg.trim_prefix("--preview-drive-steer="))
		elif arg.begins_with("--preview-drive-brake="):
			preview_drive_brake = float(arg.trim_prefix("--preview-drive-brake="))
		elif arg.begins_with("--preview-drive-pulse="):
			preview_drive_pulse = float(arg.trim_prefix("--preview-drive-pulse="))
		elif arg.begins_with("--preview-drive-reverse-after="):
			preview_drive_reverse_after = float(arg.trim_prefix("--preview-drive-reverse-after="))
		elif arg == "--preview-race-log":
			preview_race_log = true
		elif arg.begins_with("--preview-hide-body-material="):
			preview_hide_body_material = arg.trim_prefix("--preview-hide-body-material=")
		elif arg == "--preview-hide-cockpit-wheel":
			preview_hide_cockpit_wheel = true
		elif arg.begins_with("--preview-pitch="):
			preview_camera_pitch = float(arg.trim_prefix("--preview-pitch="))
		elif arg == "--preview-doors":
			preview_doors = true
		elif arg == "--preview-hood":
			preview_hood = true
		elif arg == "--preview-trunk":
			preview_trunk = true
		elif arg == "--preview-body":
			preview_body = true
		elif arg == "--preview-deselect":
			preview_deselect = true
		elif arg.begins_with("--preview-spawn="):
			preview_spawn = int(arg.trim_prefix("--preview-spawn="))
		elif arg == "--preview-info":
			preview_info = true
		elif arg == "--preview-physics":
			preview_physics = true
		elif arg == "--preview-fall":
			preview_fall = true
		elif arg == "--preview-vr":
			preview_vr = true
		elif arg == "--preview-vr-toggle":
			preview_vr_toggle = true
		elif arg == "--preview-race-stop":
			preview_race_stop = true
		elif arg.begins_with("--preview-wait="):
			preview_wait = float(arg.trim_prefix("--preview-wait="))
		elif arg.begins_with("--preview-plate-mode="):
			car_plate_mode = clampi(int(arg.trim_prefix("--preview-plate-mode=")), 0, 2)
		elif arg.begins_with("--preview-drive-throttle="):
			preview_drive_throttle = float(arg.trim_prefix("--preview-drive-throttle="))
		elif arg.begins_with("--preview-tuning-group="):
			preview_tune_group = int(arg.trim_prefix("--preview-tuning-group="))
		elif arg.begins_with("--preview-tuning-option="):
			preview_tune_option = int(arg.trim_prefix("--preview-tuning-option="))
		elif arg.begins_with("--preview-shot="):
			shot_path = arg.trim_prefix("--preview-shot=")
		elif arg.begins_with("--preview-yaw="):
			desktop_preview_yaw = float(arg.trim_prefix("--preview-yaw="))
		elif arg.begins_with("--preview-env-energy="):
			desktop_env_energy = float(arg.trim_prefix("--preview-env-energy="))

	cars_container = Node3D.new()
	cars_container.name = "CarsContainer"
	add_child(cars_container)
	_create_hint()
	_build_palette()
	_build_paint_ui()
	_build_body_ui()
	_build_features_ui()
	_build_spawn_ui()
	_build_info_ui()
	_build_tuning_ui()
	_build_calibration_ui()
	_apply_menu_overlay()
	_set_menu_detached(true)
	_load_car(car_to_load)
	camera.rotation_degrees = Vector3(preview_camera_pitch, 0, 0)
	if preview_spawn > 1:
		for i in range(1, preview_spawn):
			_spawn_car((car_to_load + i) % cars.size())
		_reset_all_cars()
	if preview_color >= 0:
		_set_color(preview_color)
	if preview_scale >= 0:
		_set_scale(preview_scale)
	if preview_saturation >= 0:
		_set_saturation(preview_saturation)
	if preview_finish >= 0:
		_set_finish(preview_finish)
	if preview_paint_preset >= 0:
		_set_paint_preset(preview_paint_preset)
	elif preview_custom_hue >= 0.0:
		custom_hue = fposmod(preview_custom_hue, 1.0)
		if preview_custom_sat >= 0.0:
			custom_sat = clampf(preview_custom_sat, 0.0, 1.0)
		if preview_custom_val >= 0.0:
			custom_value = clampf(preview_custom_val, 0.05, 1.0)
		custom_color_enabled = true
		paint_color_name = "Свой цвет"
		saturation_index = saturation_levels.size() - 1
		_apply_color()
		_refresh_paint_ui()
		_update_palette_highlight()
	if preview_tuning and not tuning_groups.is_empty():
		tuning_group_index = clampi(preview_tune_group, 0, tuning_groups.size() - 1)
		if preview_tune_option >= 0:
			var parts: Array = tuning_groups[tuning_group_index].get("parts", [])
			var sel := clampi(preview_tune_option - 1, -1, parts.size() - 1)
			tuning_selection[tuning_group_index] = sel
			_apply_tuning()
			_refresh_tuning_ui()
	if preview_calibrate:
		_enter_calibration()
	elif preview_hide_menu:
		_set_menu_open(false)
	else:
		_set_menu_open(true)
		if preview_tuning:
			_open_tuning()
		if preview_features:
			_open_features()
		if preview_garage:
			_open_garage()
		if preview_paint:
			_open_paint()
	if preview_doors:
		_toggle_doors()
	if preview_hood:
		_toggle_hood()
	if preview_trunk:
		_toggle_trunk()
	if preview_body and not preview_hide_menu:
		_open_body()
	if preview_deselect:
		_deselect_all()
	if preview_info:
		_set_info_enabled(true)
	if preview_physics:
		_set_physics_mode(true)
	if preview_fall:
		for slot in car_slots:
			var fall_root: Node3D = slot.get("root")
			if fall_root != null:
				fall_root.global_position.y += 1.0
				_start_car_falling(slot)
	if preview_vr:
		_set_vr_room(true)
	if preview_vr_toggle:
		_toggle_vr_room()
		await get_tree().create_timer(0.85).timeout
	if preview_race_stop:
		var stop_frames := 0
		while (car_root == null or not car_root.visible) and stop_frames < 120:
			await get_tree().process_frame
			stop_frames += 1
		await get_tree().create_timer(0.20).timeout
		_start_drive()
		await get_tree().create_timer(0.30).timeout
		_stop_drive()
		await get_tree().create_timer(0.15).timeout
	if preview_drive:
		_preview_start_drive(preview_drive_menu)
	if preview_wait > 0.0:
		await get_tree().create_timer(preview_wait).timeout
	if shot_path != "":
		_save_preview_shot(shot_path)


func _preview_start_drive(show_menu: bool = false) -> void:
	var frames := 0
	while (car_root == null or not car_root.visible) and frames < 120:
		await get_tree().process_frame
		frames += 1
	_start_drive()
	if preview_no_cockpit:
		cockpit_view = false
		_update_cockpit_camera(0.0)
	if show_menu:
		_set_menu_open(true)


func _save_preview_shot(path: String) -> void:
	for i in range(30):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("Preview screenshot: no image")
	else:
		var err := img.save_png(path)
		if err != OK:
			push_error("Preview screenshot save failed: " + path)
	get_tree().quit()


func _create_hint() -> void:
	hint_label = Label3D.new()
	hint_label.pixel_size = 0.0011
	hint_label.font_size = 36
	hint_label.outline_size = 8
	hint_label.modulate = Color(1, 1, 1, 0.95)
	hint_label.no_depth_test = true
	hint_label.position = Vector3(0.0, 0.48, -1.25)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	camera.add_child(hint_label)
	_update_hint()


func _update_hint() -> void:
	if hint_label == null:
		return
	# Keep the viewport clean while just looking at the car or driving. The hint is
	# only a menu/setup aid, so it is shown while the menu or floor calibration is open.
	hint_label.visible = menu_open or calibration_mode or desktop_preview or drive_mode
	if calibration_mode:
		var cm := int(round(floor_y * 100.0))
		var sign_text := "+" if cm > 0 else ""
		hint_label.text = "Калибровка пола · смещение %s%d см\n«Пол» и «Стол» помнят свои высоты\nA/X справа — начать · A/X слева — выше · B/Y слева — ниже\nB/Y справа — сброс текущей · триггер — кнопки" % [sign_text, cm]
		return
	if drive_mode and not menu_open:
		var kmh := int(round(abs(drive_speed) * 3.6))
		var race_env := "VR-комната" if vr_room_enabled else "AR-пол"
		var view_name := "кабина" if cockpit_view else "снаружи"
		hint_label.text = "Заезд 1:10 · %s · %d км/ч · вид: %s\nГаз — верхний курок справа · тормоз/реверс — нижний курок справа\nРучник (передние) — нижний курок слева · руль — правый стик\nВид — A слева · меню — левый стик" % [race_env, kmh, view_name]
		return
	var car_name := ""
	if car_index >= 0 and car_index < cars.size():
		car_name = str(cars[car_index].get("name", ""))
	if car_name.is_empty():
		car_name = "нет машины"
	if menu_open and menu_mode == "paint":
		hint_label.text = "Цвет и покрытие\nКруг — тон и насыщенность · полоса — темнее/ярче\nПресеты и Комплекты — готовые варианты · Назад — в меню\nКлик левого стика — закрыть"
	elif menu_open and menu_mode == "body":
		hint_label.text = "Кузов\nДвери, капот и багажник — кнопки на панели\n«Назад» — в меню · клик левого стика — закрыть"
	elif menu_open and menu_mode == "tuning":
		if tuning_groups.is_empty():
			hint_label.text = "Тюнинг недоступен\nДля этой машины детали тюнинга не подключены\n«Назад» — кнопка на панели · ладонь вниз — закрыть"
		else:
			tuning_group_index = clampi(tuning_group_index, 0, tuning_groups.size() - 1)
			var group_title := str(tuning_groups[tuning_group_index].get("title", ""))
			hint_label.text = "Тюнинг: %s\nГруппа %d из %d · триггер — выбрать вариант\n«Назад» — к меню · ладонь вниз — закрыть" % [group_title, tuning_group_index + 1, tuning_groups.size()]
	elif menu_open and menu_mode == "garage":
		hint_label.text = "Гараж · машин: %d из %d\nКнопка модели — спавн её в ряд рядом\nУбрать — последняя машина · Ряд — расставить всех" % [car_slots.size(), MAX_CARS]
	elif menu_open:
		var detached_line := "\nМеню в мире — граб за руку: поворот+сдвиг; триггер: сдвиг" if menu_detached else ""
		var feats: PackedStringArray = []
		if headlights_on:
			feats.append("фары вкл")
		if tint_index > 0:
			feats.append("тон %s" % str(tint_labels[tint_index]))
		if chrome_deleted:
			feats.append("хром стёрт")
		if interior_index > 0:
			feats.append("салон %s" % str(interior_presets[interior_index]["name"]))
		if turntable_on:
			feats.append("поворотный стол")
		if physics_mode:
			feats.append("гравитация")
		var feat_line := ("\nАктивно: " + ", ".join(feats)) if not feats.is_empty() else ""
		var ab_line := ""
		if not ab_a.is_empty() and ab_b.is_empty():
			ab_line = "\nA/B: цвет A записан — выбери второй и нажми A/B"
		elif not ab_a.is_empty():
			ab_line = "\nA/B: показан цвет %s — нажми для переключения" % ("B" if ab_show_b else "A")
		hint_label.text = "%s · %s\nМашина · масштаб · разделы меню%s%s%s\nТриггер — кнопка на панели · клик левого стика — закрыть" % [car_name, scale_labels[scale_index], detached_line, feat_line, ab_line]
	else:
		var multi_line := "\nНад каждой машиной — панель: граб за фон — двигать, клик триггером — выбрать" if car_slots.size() > 1 else ""
		var physics_line := "\nГравитация: хват — взять машину, отпусти — упадёт" if physics_mode else ""
		hint_label.text = "%s · %s\nКлик левого стика — меню\nВперёд: левый стик — от себя; правый стик — поворот\nХват — взять машину рукой · одна рука — крутить · два хвата на машине — размер%s%s" % [car_name, scale_labels[scale_index], multi_line, physics_line]


func _update_grab() -> void:
	if desktop_preview or drive_mode:
		_clear_grabs()
		return
	# With the menu or the floor calibration open a grip press only clicks the
	# buttons the ray rests on; cars are not grabbed there.
	if menu_open or calibration_mode:
		if not grab_offsets.is_empty():
			grab_offsets.clear()
			two_hand_grab.clear()
		grip_press_pos.clear()
		return
	for side in ["left", "right"]:
		var controller: XRController3D = left_controller if side == "left" else right_controller
		var ray: RayCast3D = left_ray if side == "left" else right_ray
		if controller == null:
			continue
		var down := controller.get_float("grip") > 0.5
		if down and not grip_press_pos.has(side):
			grip_press_pos[side] = controller.global_position
			# Proximity grab: the hand takes the nearest car it touches, each
			# hand on its own. A hand holding the trigger never grabs: clicks
			# live on the trigger, the trigger never moves a car.
			if controller.get_float("trigger") > 0.5:
				continue
			var slot := _nearest_slot_to_hand(controller.global_position)
			if slot.is_empty() and ray != null and ray.is_colliding():
				# No car under the hand: a press aimed at a car still takes it,
				# while a press on a name plate leaves it to the plate drag.
				var col: Object = ray.get_collider()
				if _panel_slot_for_collider(col).is_empty():
					slot = _find_slot_for_collider(col)
			if slot.is_empty():
				continue
			if slot != selected_slot:
				_select_slot(slot)
			var root: Node3D = slot.get("root")
			if root != null:
				slot["falling"] = false
				slot["fall_vel_y"] = 0.0
				grab_offsets[side] = {
					"slot": slot,
					"ctrl_tf": controller.global_transform,
					"car_tf": root.global_transform,
				}
				two_hand_grab.clear()
				if grab_offsets.has("left") and grab_offsets.has("right") \
						and (grab_offsets["left"] as Dictionary)["slot"] == slot:
					_start_two_hand_scale()
		elif not down and grip_press_pos.has(side):
			grip_press_pos.erase(side)
			if grab_offsets.has(side):
				_release_hand_grab(side)
	# Two holds on one car pinch-scale it; every other hold carries its car.
	var both_held := grab_offsets.has("left") and grab_offsets.has("right")
	var same_slot: bool = both_held \
		and (grab_offsets["left"] as Dictionary)["slot"] == (grab_offsets["right"] as Dictionary)["slot"]
	if both_held and same_slot and not two_hand_grab.is_empty():
		_update_two_hand_scale()
		return
	for side in ["left", "right"]:
		if not grab_offsets.has(side):
			continue
		if both_held and same_slot:
			continue
		var ctrl: XRController3D = left_controller if side == "left" else right_controller
		# A hand holding the trigger clicks, it never moves the car.
		if ctrl.get_float("trigger") > 0.5:
			continue
		var hold: Dictionary = grab_offsets[side]
		var slot_root: Node3D = hold["slot"].get("root")
		if slot_root == null:
			grab_offsets.erase(side)
			continue
		# Rigid follow: the car keeps its pose relative to the hand, so one
		# hand carries it and rotates it in every plane.
		var delta := ctrl.global_transform * (hold["ctrl_tf"] as Transform3D).inverse()
		slot_root.global_transform = delta * (hold["car_tf"] as Transform3D)


func _clear_grabs() -> void:
	grab_offsets.clear()
	two_hand_grab.clear()
	grip_press_pos.clear()


func _set_physics_mode(enabled: bool) -> void:
	if physics_mode == enabled:
		return
	if enabled:
		if drive_mode:
			_stop_drive()
		turntable_on = false
		_update_feature_labels()
		physics_mode = true
		_clear_grabs()
		# Turning physics on must drop every car that is currently hanging in
		# the air; cars already standing on a surface settle immediately.
		for slot in car_slots:
			_start_car_falling(slot)
	else:
		physics_mode = false
		for slot in car_slots:
			slot["falling"] = false
			slot["fall_vel_y"] = 0.0
	_update_physics_label()
	_update_hint()


func _update_physics_label() -> void:
	if physics_toggle_label != null:
		physics_toggle_label.text = "Гравитация: вкл" if physics_mode else "Гравитация: выкл"


func _update_vr_label() -> void:
	if vr_toggle_label != null:
		vr_toggle_label.text = "VR: вкл" if vr_room_enabled else "VR: выкл"


func _toggle_vr_room() -> void:
	if transition_active:
		return
	# Fade through black while the room, passthrough and race start swap, so
	# AR -> VR feels like a scene transition instead of a hard cut.
	transition_active = true
	transition_to_vr = not vr_room_enabled
	transition_elapsed = 0.0
	transition_mid_done = false
	_ensure_fade_overlay()
	fade_overlay.visible = true
	fade_material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)


func _ensure_fade_overlay() -> void:
	if fade_overlay != null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	fade_overlay = MeshInstance3D.new()
	fade_overlay.name = "RaceTransitionFade"
	fade_overlay.mesh = quad
	fade_material = StandardMaterial3D.new()
	fade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fade_material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	fade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fade_material.no_depth_test = true
	fade_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	fade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	fade_material.render_priority = 100
	fade_overlay.material_override = fade_material
	fade_overlay.position = Vector3(0.0, 0.0, -0.5)
	fade_overlay.visible = false
	camera.add_child(fade_overlay)


func _update_race_transition(delta: float) -> void:
	if not transition_active or fade_overlay == null or fade_material == null:
		return
	transition_elapsed += delta
	var fade_out_end := TRANSITION_FADE_OUT
	var switch_end := fade_out_end + TRANSITION_HOLD
	var total := switch_end + TRANSITION_FADE_IN
	var alpha := 0.0
	if transition_elapsed < fade_out_end:
		alpha = clampf(transition_elapsed / TRANSITION_FADE_OUT, 0.0, 1.0)
	elif transition_elapsed < switch_end:
		alpha = 1.0
	else:
		alpha = 1.0 - clampf((transition_elapsed - switch_end) / TRANSITION_FADE_IN, 0.0, 1.0)
	if transition_elapsed >= fade_out_end and not transition_mid_done:
		transition_mid_done = true
		_apply_vr_transition_switch()
	fade_material.albedo_color = Color(0.0, 0.0, 0.0, alpha)
	if transition_elapsed >= total:
		transition_active = false
		fade_overlay.visible = false
		fade_material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)


func _apply_vr_transition_switch() -> void:
	var was_racing := drive_mode
	if was_racing:
		# Restore the showroom car, swap the backdrop, then start the run again
		# on the new floor/track.
		_stop_drive(false)
	_set_vr_room(transition_to_vr)
	if was_racing or transition_to_vr:
		_start_drive()


func _set_vr_room(enabled: bool) -> void:
	if vr_room_enabled == enabled:
		return
	vr_room_enabled = enabled
	if enabled:
		_ensure_vr_room()
		_position_vr_room()
	if not enabled:
		_clear_race_props()
	if vr_room_root != null:
		vr_room_root.visible = enabled
	if vr_room_walls != null:
		vr_room_walls.collision_layer = RACE_GROUND_LAYER if enabled else 0
	if not desktop_preview:
		get_viewport().transparent_bg = not enabled
		if xr_interface != null:
			xr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE if enabled \
				else XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
	if env_world != null and env_world.environment != null:
		if enabled:
			env_world.environment.background_mode = Environment.BG_COLOR
			env_world.environment.background_color = Color(0.012, 0.015, 0.022)
		elif desktop_preview:
			env_world.environment.background_mode = Environment.BG_COLOR
			env_world.environment.background_color = Color(0.08, 0.09, 0.12)
		else:
			env_world.environment.background_mode = Environment.BG_CLEAR_COLOR
	_update_vr_label()


func _position_vr_room() -> void:
	if vr_room_root == null:
		return
	var cam := camera.global_transform
	var forward := -cam.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)
	forward = forward.normalized()
	vr_room_root.global_position = Vector3(cam.origin.x, floor_y, cam.origin.z)
	vr_room_root.rotation.y = atan2(-forward.x, -forward.z)


func _make_room_material(color: Color, roughness: float = 0.9, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = emission_energy
	return mat


func _add_room_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_ring(parent: Node3D, inner_radius: float, outer_radius: float, segments: int, y: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var o0 := Vector3(cos(a0) * outer_radius, y, sin(a0) * outer_radius)
		var o1 := Vector3(cos(a1) * outer_radius, y, sin(a1) * outer_radius)
		var n0 := Vector3(cos(a0) * inner_radius, y, sin(a0) * inner_radius)
		var n1 := Vector3(cos(a1) * inner_radius, y, sin(a1) * inner_radius)
		for v in [o0, n0, o1, o1, n0, n1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	(mi.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	parent.add_child(mi)


func _race_track_points() -> Array:
	# Closed, winding RC loop around the player. P0 is the start/finish point in
	# front of the viewer; the rest add two chicanes and a wide back straight.
	return [
		Vector2(0.0, -3.8),
		Vector2(2.6, -3.4),
		Vector2(4.4, -2.0),
		Vector2(4.8, 0.0),
		Vector2(3.6, 1.2),
		Vector2(4.4, 3.0),
		Vector2(2.4, 4.0),
		Vector2(0.3, 3.3),
		Vector2(-1.8, 4.0),
		Vector2(-4.1, 3.1),
		Vector2(-4.8, 1.0),
		Vector2(-3.7, -0.8),
		Vector2(-4.4, -2.6),
		Vector2(-2.6, -3.4),
	]


func _sample_closed_catmull(points: Array, per_segment: int = 20) -> Array:
	var samples: Array = []
	var count := points.size()
	for i in range(count):
		var p0: Vector2 = points[(i - 1 + count) % count]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % count]
		var p3: Vector2 = points[(i + 2) % count]
		for s in range(per_segment):
			var t := float(s) / float(per_segment)
			var t2 := t * t
			var t3 := t2 * t
			var pos := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			samples.append(Vector3(pos.x, 0.0, pos.y))
	return samples


func _track_tangent(samples: Array, index: int) -> Vector3:
	var count := samples.size()
	if count < 3:
		return Vector3(0.0, 0.0, -1.0)
	var prev: Vector3 = samples[(index - 1 + count) % count]
	var next: Vector3 = samples[(index + 1) % count]
	var tangent := next - prev
	tangent.y = 0.0
	if tangent.length_squared() < 0.000001:
		return Vector3(0.0, 0.0, -1.0)
	return tangent.normalized()


func _add_track_ribbon(parent: Node3D, samples: Array, offset: float, half_width: float, y: float, mat: Material) -> void:
	var count := samples.size()
	if count < 3:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(count):
		var j := (i + 1) % count
		var a: Vector3 = samples[i]
		var b: Vector3 = samples[j]
		var ta := _track_tangent(samples, i)
		var tb := _track_tangent(samples, j)
		var sa := ta.cross(Vector3.UP).normalized()
		var sb := tb.cross(Vector3.UP).normalized()
		var a0 := a + sa * (offset - half_width)
		var a1 := a + sa * (offset + half_width)
		var b0 := b + sb * (offset - half_width)
		var b1 := b + sb * (offset + half_width)
		a0.y = y
		a1.y = y
		b0.y = y
		b1.y = y
		for v in [a0, b0, b1, a0, b1, a1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	parent.add_child(mi)


func _add_track_visual(parent: Node3D, asphalt: Material, line_mat: Material, trim_mat: Material, curb_mat: Material) -> void:
	vr_track_samples = _sample_closed_catmull(_race_track_points(), 20)
	if vr_track_samples.is_empty():
		return
	vr_track_start = vr_track_samples[0]
	vr_track_start_tangent = _track_tangent(vr_track_samples, 0)
	var half := RACE_TRACK_WIDTH * 0.5
	_add_track_ribbon(parent, vr_track_samples, 0.0, half, 0.006, asphalt)
	_add_track_ribbon(parent, vr_track_samples, half - 0.030, 0.022, 0.011, line_mat)
	_add_track_ribbon(parent, vr_track_samples, -half + 0.030, 0.022, 0.011, line_mat)
	_add_track_ribbon(parent, vr_track_samples, half + 0.015, 0.022, 0.011, curb_mat)
	# Checkered start/finish line across the full track width.
	var side := vr_track_start_tangent.cross(Vector3.UP).normalized()
	var yaw := atan2(-vr_track_start_tangent.x, -vr_track_start_tangent.z)
	var tile_w := RACE_TRACK_WIDTH / 8.0
	for i in range(8):
		var lateral := (float(i) - 3.5) * tile_w
		var tile_mat := line_mat if i % 2 == 0 else trim_mat
		var tile := _add_room_box(
			parent,
			vr_track_start + side * lateral + Vector3(0.0, 0.017, 0.0),
			Vector3(tile_w - 0.004, 0.008, 0.055),
			tile_mat
		)
		tile.rotation.y = yaw


func _add_race_ramp(parent: Node3D, pos: Vector3, yaw: float, length: float, width: float, start_h: float, end_h: float, mat: Material) -> void:
	var hw := width * 0.5
	var a := Vector3(-hw, start_h, 0.0)
	var b := Vector3(hw, start_h, 0.0)
	var c := Vector3(hw, end_h, -length)
	var d := Vector3(-hw, end_h, -length)
	var e := Vector3(-hw, 0.0, 0.0)
	var f := Vector3(hw, 0.0, 0.0)
	var g := Vector3(-hw, 0.0, -length)
	var h := Vector3(hw, 0.0, -length)
	var slope := end_h - start_h
	var top_n := Vector3(0.0, length, slope).normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [
		[a, b, c, top_n], [a, c, d, top_n],
		[e, g, h, Vector3.DOWN], [e, h, f, Vector3.DOWN],
		[a, e, f, Vector3.BACK], [a, f, b, Vector3.BACK],
		[d, c, h, Vector3.FORWARD], [d, h, g, Vector3.FORWARD],
		[a, d, g, Vector3.LEFT], [a, g, e, Vector3.LEFT],
		[b, f, h, Vector3.RIGHT], [b, h, c, Vector3.RIGHT],
	]:
		for v in [face[0], face[1], face[2]]:
			st.set_normal(face[3])
			st.add_vertex(v)
	var body := StaticBody3D.new()
	body.collision_layer = RACE_GROUND_LAYER
	body.collision_mask = 0
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a, b, c, d, e, f, g, h])
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	body.add_child(mi)
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)


func _add_race_platform(parent: Node3D, pos: Vector3, yaw: float, length: float, width: float, height: float, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = RACE_GROUND_LAYER
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, length)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = shape.size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)
	body.position = Vector3(pos.x, height * 0.5, pos.z)
	body.rotation.y = yaw
	parent.add_child(body)


func _add_race_tabletop(parent: Node3D, sample_index: int, height: float, ramp_len: float, platform_len: float, mat: Material) -> void:
	if vr_track_samples.is_empty():
		return
	var idx := posmod(sample_index, vr_track_samples.size())
	var pos: Vector3 = vr_track_samples[idx]
	var tangent := _track_tangent(vr_track_samples, idx)
	var yaw := atan2(-tangent.x, -tangent.z)
	_add_race_ramp(parent, pos, yaw, ramp_len, RACE_TRACK_WIDTH, 0.0, height, mat)
	_add_race_platform(parent, pos + tangent * (ramp_len + platform_len * 0.5), yaw, platform_len, RACE_TRACK_WIDTH, height, mat)
	_add_race_ramp(parent, pos + tangent * (ramp_len + platform_len), yaw, ramp_len, RACE_TRACK_WIDTH, height, 0.0, mat)
	race_ramp_regions.append(Vector2i(idx - 6, idx + int(ceil((2.0 * ramp_len + platform_len) / 0.10)) + 6))


func _add_race_cone(parent: Node3D, pos_local: Vector3) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = RACE_CONE_LAYER
	body.collision_mask = RACE_GROUND_LAYER | RACE_LAYER
	body.mass = 0.008
	body.continuous_cd = true
	body.linear_damp = 0.15
	body.angular_damp = 0.35
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0.0, -0.04, 0.0)
	var shape := CylinderShape3D.new()
	shape.radius = 0.028
	shape.height = 0.11
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var orange := _make_room_material(Color(0.92, 0.28, 0.04), 0.72)
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.008
	cone_mesh.bottom_radius = 0.035
	cone_mesh.height = 0.12
	cone_mesh.radial_segments = 12
	var cone_visual := MeshInstance3D.new()
	cone_visual.mesh = cone_mesh
	cone_visual.material_override = orange
	body.add_child(cone_visual)
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.018
	band_mesh.bottom_radius = 0.024
	band_mesh.height = 0.016
	band_mesh.radial_segments = 12
	var band_visual := MeshInstance3D.new()
	band_visual.mesh = band_mesh
	band_visual.material_override = _make_room_material(Color(0.88, 0.88, 0.82), 0.6)
	band_visual.position = Vector3(0.0, 0.006, 0.0)
	body.add_child(band_visual)
	body.position = pos_local
	parent.add_child(body)


func _sample_in_ramp_region(index: int) -> bool:
	for region in race_ramp_regions:
		if index >= int(region.x) and index <= int(region.y):
			return true
	return false


func _ensure_race_props() -> void:
	if race_props_root != null or not vr_room_enabled or vr_room_root == null:
		return
	race_props_root = Node3D.new()
	race_props_root.name = "RaceProps"
	vr_room_root.add_child(race_props_root)
	race_ramp_regions.clear()
	var ramp_mat := _make_room_material(Color(0.34, 0.29, 0.21), 0.86)
	ramp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Launch ramp on the front straight, two tabletop jumps around the loop.
	if not vr_track_samples.is_empty():
		var launch_idx := 10
		var launch_pos: Vector3 = vr_track_samples[launch_idx]
		var launch_tan := _track_tangent(vr_track_samples, launch_idx)
		_add_race_ramp(race_props_root, launch_pos, atan2(-launch_tan.x, -launch_tan.z),
			0.70, RACE_TRACK_WIDTH, 0.0, 0.13, ramp_mat)
		race_ramp_regions.append(Vector2i(launch_idx - 6, launch_idx + 10))
	_add_race_tabletop(race_props_root, 165, 0.12, 0.55, 0.40, ramp_mat)
	_add_race_tabletop(race_props_root, 210, 0.08, 0.45, 0.30, ramp_mat)
	# Knockable traffic cones along the edges of the winding track.
	for c in [18, 26, 42, 56, 70, 84, 100, 114, 128, 142, 152, 184, 194, 222, 236, 250, 264, 274]:
		if _sample_in_ramp_region(c) or vr_track_samples.is_empty():
			continue
		var sample: Vector3 = vr_track_samples[posmod(c, vr_track_samples.size())]
		var side := _track_tangent(vr_track_samples, c).cross(Vector3.UP).normalized()
		var lateral := (RACE_TRACK_WIDTH * 0.5 - 0.11) * (1.0 if c % 2 == 0 else -1.0)
		var point := sample + side * lateral
		_add_race_cone(race_props_root, Vector3(point.x, 0.06, point.z))


func _clear_race_props() -> void:
	race_ramp_regions.clear()
	if race_props_root != null:
		race_props_root.queue_free()
		race_props_root = null


func _ensure_vr_room() -> void:
	if vr_room_root != null:
		return
	vr_room_root = Node3D.new()
	vr_room_root.name = "VRRoom"
	add_child(vr_room_root)
	var floor_mat := _make_room_material(Color(0.17, 0.14, 0.11), 0.92)
	var wall_mat := _make_room_material(Color(0.20, 0.23, 0.28), 0.92)
	var trim_mat := _make_room_material(Color(0.055, 0.065, 0.085), 0.85)
	var asphalt := _make_room_material(Color(0.045, 0.05, 0.058), 0.96)
	var line_mat := _make_room_material(Color(0.85, 0.85, 0.80), 0.65)
	var curb_mat := _make_room_material(Color(0.62, 0.10, 0.08), 0.78)
	var lamp_mat := _make_room_material(Color(1.0, 0.93, 0.80), 0.4, Color(1.0, 0.90, 0.72), 3.0)
	# 12 x 10 m: about five times the area of the old 5.4 x 4.6 m room.
	_add_room_box(vr_room_root, Vector3(0.0, -0.04, 0.0), Vector3(12.0, 0.08, 10.0), floor_mat)
	_add_room_box(vr_room_root, Vector3(0.0, 1.60, 5.00), Vector3(12.0, 3.2, 0.12), wall_mat)
	_add_room_box(vr_room_root, Vector3(0.0, 1.60, -5.00), Vector3(12.0, 3.2, 0.12), wall_mat)
	_add_room_box(vr_room_root, Vector3(6.00, 1.60, 0.0), Vector3(0.12, 3.2, 10.0), wall_mat)
	_add_room_box(vr_room_root, Vector3(-6.00, 1.60, 0.0), Vector3(0.12, 3.2, 10.0), wall_mat)
	# Skirting, ceiling and light panels.
	_add_room_box(vr_room_root, Vector3(0.0, 0.09, 4.92), Vector3(12.0, 0.18, 0.05), trim_mat)
	_add_room_box(vr_room_root, Vector3(0.0, 0.09, -4.92), Vector3(12.0, 0.18, 0.05), trim_mat)
	_add_room_box(vr_room_root, Vector3(5.92, 0.09, 0.0), Vector3(0.05, 0.18, 10.0), trim_mat)
	_add_room_box(vr_room_root, Vector3(-5.92, 0.09, 0.0), Vector3(0.05, 0.18, 10.0), trim_mat)
	_add_room_box(vr_room_root, Vector3(0.0, 3.26, 0.0), Vector3(12.0, 0.10, 10.0), trim_mat)
	for lx in [-3.0, 3.0]:
		for lz in [-2.2, 2.2]:
			_add_room_box(vr_room_root, Vector3(lx, 3.19, lz), Vector3(2.4, 0.025, 0.42), lamp_mat)
	# A door, window and sign on the far wall make it read as a room.
	var door_mat := _make_room_material(Color(0.075, 0.095, 0.12), 0.72)
	var window_mat := _make_room_material(Color(0.025, 0.045, 0.075), 0.22, Color(0.07, 0.14, 0.24), 0.55)
	_add_room_box(vr_room_root, Vector3(-3.20, 1.15, -4.925), Vector3(1.15, 2.30, 0.06), door_mat)
	_add_room_box(vr_room_root, Vector3(-2.75, 1.08, -4.885), Vector3(0.035, 0.13, 0.035), line_mat)
	_add_room_box(vr_room_root, Vector3(2.30, 1.85, -4.925), Vector3(2.60, 1.30, 0.055), window_mat)
	_add_room_box(vr_room_root, Vector3(2.30, 2.53, -4.88), Vector3(2.74, 0.06, 0.045), trim_mat)
	_add_room_box(vr_room_root, Vector3(2.30, 1.17, -4.88), Vector3(2.74, 0.06, 0.045), trim_mat)
	_add_room_box(vr_room_root, Vector3(1.00, 1.85, -4.88), Vector3(0.06, 1.30, 0.045), trim_mat)
	_add_room_box(vr_room_root, Vector3(3.60, 1.85, -4.88), Vector3(0.06, 1.30, 0.045), trim_mat)
	var sign_label := Label3D.new()
	sign_label.text = "MR AUTO RACE"
	sign_label.font_size = 72
	sign_label.pixel_size = 0.0038
	sign_label.modulate = Color(0.90, 0.84, 0.68, 0.95)
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.position = Vector3(0.0, 3.00, -4.89)
	vr_room_root.add_child(sign_label)
	_add_track_visual(vr_room_root, asphalt, line_mat, trim_mat, curb_mat)
	# Warm local lights; the HDRI/ambient already lights the room, these keep
	# the corners and the car from going flat.
	for lx in [-3.0, 3.0]:
		for lz in [-2.2, 2.2]:
			var light := OmniLight3D.new()
			light.position = Vector3(lx, 2.90, lz)
			light.light_color = Color(1.0, 0.90, 0.74)
			light.light_energy = 1.0
			light.omni_range = 9.0
			vr_room_root.add_child(light)
	# Wall collisions for the race body.
	vr_room_walls = StaticBody3D.new()
	vr_room_walls.name = "VRRoomWalls"
	vr_room_walls.collision_layer = RACE_GROUND_LAYER
	vr_room_walls.collision_mask = 0
	vr_room_root.add_child(vr_room_walls)
	for wall in [
		{"pos": Vector3(0.0, 1.60, 5.00), "size": Vector3(12.0, 3.2, 0.12)},
		{"pos": Vector3(0.0, 1.60, -5.00), "size": Vector3(12.0, 3.2, 0.12)},
		{"pos": Vector3(6.00, 1.60, 0.0), "size": Vector3(0.12, 3.2, 10.0)},
		{"pos": Vector3(-6.00, 1.60, 0.0), "size": Vector3(0.12, 3.2, 10.0)},
	]:
		var shape := BoxShape3D.new()
		shape.size = wall["size"]
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = wall["pos"]
		vr_room_walls.add_child(col)
	vr_room_root.visible = false


func _cycle_car_plates() -> void:
	car_plate_mode = (car_plate_mode + 1) % 3
	for slot in car_slots:
		_apply_car_plate_style(slot)
	_update_data_button_label()
	_update_hint()


func _update_data_button_label() -> void:
	if data_button_label == null:
		return
	match car_plate_mode:
		0:
			data_button_label.text = "Данные"
		1:
			data_button_label.text = "Скрыть"
		_:
			data_button_label.text = "Показать"


func _yaw_from_basis(basis: Basis) -> float:
	var x_axis := basis.x
	x_axis.y = 0.0
	if x_axis.length_squared() < 0.0001:
		return 0.0
	x_axis = x_axis.normalized()
	return atan2(-x_axis.z, x_axis.x)


func _update_falling(delta: float) -> void:
	for slot in car_slots:
		if not bool(slot.get("falling", false)):
			continue
		var root: Node3D = slot.get("root")
		if root == null:
			slot["falling"] = false
			continue
		var vy := float(slot.get("fall_vel_y", 0.0)) - 9.8 * delta
		var pos := root.global_position
		pos.y += vy * delta
		var surface_y := floor_y
		var target_basis: Basis = slot.get("upright_basis", Basis.IDENTITY)
		var current_rot := root.global_transform.basis.orthonormalized()
		var new_rot := current_rot.slerp(target_basis, clampf(delta * 6.0, 0.0, 1.0))
		var sc := root.scale
		if pos.y <= surface_y:
			pos.y = surface_y
			if absf(vy) > 1.0:
				vy = -vy * 0.16
				slot["fall_vel_y"] = vy
			else:
				vy = 0.0
				slot["fall_vel_y"] = 0.0
				slot["falling"] = false
				new_rot = target_basis
		else:
			slot["fall_vel_y"] = vy
		root.global_transform = Transform3D(new_rot.scaled(sc), Vector3(pos.x, pos.y, pos.z))


# The car whose body the hand touches, measured in car-local space: a hand at
# the roof, side or nose grabs, while a pointing hand held away does not.
func _nearest_slot_to_hand(pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_dist := INF
	for slot in car_slots:
		var root: Node3D = slot.get("root")
		if root == null or not root.visible:
			continue
		var st := slot["state"] as Dictionary
		var sc := float(scale_factors[int(st.get("scale_index", 0))]) * float(st.get("hand_scale", 1.0))
		var len := float(slot.get("length", 4.5)) * sc
		var width := float(slot.get("model_width", 2.0)) * float(slot.get("fit_scale", 1.0)) * sc
		var height := float(slot.get("roof_y", 1.4)) * sc
		var local := (root.global_transform as Transform3D).affine_inverse() * pos
		var half := Vector3(width * 0.5, height * 0.5, len * 0.5)
		var offset := Vector3(
			maxf(absf(local.x) - half.x, 0.0),
			maxf(absf(local.y - height * 0.5) - half.y, 0.0),
			maxf(absf(local.z) - half.z, 0.0))
		var d := offset.length()
		if d < HAND_GRAB_MARGIN * sc and d < best_dist:
			best_dist = d
			best = slot
	return best


func _release_hand_grab(side: String) -> void:
	var released_slot: Dictionary = {}
	if grab_offsets.has(side):
		released_slot = (grab_offsets[side] as Dictionary).get("slot", {})
	grab_offsets.erase(side)
	grip_press_pos.erase(side)
	if grab_offsets.has("left") and grab_offsets.has("right") \
			and (grab_offsets["left"] as Dictionary)["slot"] == (grab_offsets["right"] as Dictionary)["slot"]:
		_start_two_hand_scale()
		return
	two_hand_grab.clear()
	# The hand that keeps holding resumes the carry from where the car stands.
	for rest in ["left", "right"]:
		if not grab_offsets.has(rest):
			continue
		var hold: Dictionary = grab_offsets[rest]
		var ctrl: XRController3D = left_controller if rest == "left" else right_controller
		var root: Node3D = hold["slot"].get("root")
		if ctrl != null and root != null:
			hold["ctrl_tf"] = ctrl.global_transform
			hold["car_tf"] = root.global_transform
	if physics_mode and not released_slot.is_empty():
		var still_held := false
		for hold2 in grab_offsets.values():
			if (hold2 as Dictionary).get("slot") == released_slot:
				still_held = true
				break
		if not still_held:
			_start_car_falling(released_slot)


func _start_car_falling(slot: Dictionary) -> void:
	var root: Node3D = slot.get("root")
	if root == null:
		return
	slot["falling"] = true
	slot["fall_vel_y"] = 0.0
	slot["upright_basis"] = Basis(Vector3.UP, _yaw_from_basis(root.global_transform.basis))


func _start_two_hand_scale() -> void:
	if not (grab_offsets.has("left") and grab_offsets.has("right")):
		two_hand_grab.clear()
		return
	var hold: Dictionary = grab_offsets["left"]
	var other: Dictionary = grab_offsets["right"]
	if hold["slot"] != other["slot"]:
		two_hand_grab.clear()
		return
	var d := left_controller.global_position.distance_to(right_controller.global_position)
	if d < 0.05:
		return
	two_hand_grab = {
		"slot": hold["slot"],
		"d0": d,
		"s0": _slot_hand_scale(hold["slot"]),
	}


func _slot_hand_scale(slot: Dictionary) -> float:
	if slot == selected_slot:
		return hand_scale
	return float((slot["state"] as Dictionary).get("hand_scale", 1.0))


# Bringing the two gripping hands together shrinks the car, spreading them
# grows it. The pinch scale lives in the slot state, apart from the menu
# preset, so each car keeps its own hand-made size.
func _update_two_hand_scale() -> void:
	# The trigger hand clicks; it never scales the car either.
	if left_controller.get_float("trigger") > 0.5 or right_controller.get_float("trigger") > 0.5:
		return
	var slot: Dictionary = two_hand_grab["slot"]
	var d := left_controller.global_position.distance_to(right_controller.global_position)
	var d0 := float(two_hand_grab["d0"])
	if d < 0.05 or d0 < 0.01:
		return
	var hs := clampf(float(two_hand_grab["s0"]) * d / d0, 0.2, 5.0)
	(slot["state"] as Dictionary)["hand_scale"] = hs
	if slot == selected_slot:
		hand_scale = hs
		_apply_scale()
	else:
		var root: Node3D = slot.get("root")
		if root != null:
			var st := slot["state"] as Dictionary
			root.scale = Vector3.ONE * float(scale_factors[int(st.get("scale_index", 0))]) * hs





func _collect_wheels(root: Node3D, wheels: Array) -> void:
	wheels.clear()
	for nm in ["wheel_lf", "wheel_rf", "wheel_lr", "wheel_rr"]:
		var node := root.find_child(nm, true, false)
		if node is Node3D:
			var w := node as Node3D
			wheels.append({
				"node": w,
				"front": nm == "wheel_lf" or nm == "wheel_rf",
				"base_x": w.rotation.x,
				"base_y": w.rotation.y,
				"base_z": w.rotation.z,
				"spin": 0.0,
			})


func _collect_doors(root: Node3D, doors: Array) -> void:
	doors.clear()
	for nm in DOOR_ANGLES.keys():
		var node := root.find_child(str(nm), true, false)
		if node is Node3D:
			var door := node as Node3D
			doors.append({
				"node": door,
				"base": door.rotation.y,
				"target": door.rotation.y,
				"angle": float(DOOR_ANGLES[nm]),
				"open": false,
			})


func _collect_hood_trunk(root: Node3D, hood: Array, trunk: Array) -> void:
	hood.clear()
	trunk.clear()
	var hood_node := root.find_child("bonnet", true, false)
	if hood_node is Node3D:
		var hn := hood_node as Node3D
		hood.append({"node": hn, "base": hn.rotation.x, "target": hn.rotation.x, "angle": HOOD_OPEN_ANGLE})
	var trunk_node := root.find_child("boot", true, false)
	if trunk_node is Node3D:
		var tn := trunk_node as Node3D
		trunk.append({"node": tn, "base": tn.rotation.x, "target": tn.rotation.x, "angle": TRUNK_OPEN_ANGLE})


func _create_part_hitboxes(slot: Dictionary) -> void:
	var doors: Array = slot["doors"]
	var hood: Array = slot["hood"]
	var trunk: Array = slot["trunk"]
	for i in range(doors.size()):
		_attach_part_hitbox(doors[i]["node"], "door", i)
	for i in range(hood.size()):
		_attach_part_hitbox(hood[i]["node"], "hood", i)
	for i in range(trunk.size()):
		_attach_part_hitbox(trunk[i]["node"], "trunk", i)


func _attach_part_hitbox(part: Node3D, kind: String, index: int) -> void:
	var mesh_node: MeshInstance3D = null
	if part is MeshInstance3D:
		mesh_node = part as MeshInstance3D
	else:
		for child in part.get_children():
			if child is MeshInstance3D:
				mesh_node = child as MeshInstance3D
				break
	if mesh_node == null or mesh_node.mesh == null:
		return
	var shape: Shape3D = mesh_node.mesh.create_convex_shape()
	var shape_node := CollisionShape3D.new()
	if shape != null:
		shape_node.shape = shape
	else:
		var aabb := mesh_node.mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(aabb.size.x, 0.01), maxf(aabb.size.y, 0.01), maxf(aabb.size.z, 0.01))
		shape_node.shape = box
		shape_node.position = aabb.get_center()
	var body := StaticBody3D.new()
	body.name = "Pick_%s_%d" % [kind, index]
	body.collision_layer = PART_HIT_LAYER
	body.collision_mask = 0
	body.set_meta("openable_kind", kind)
	body.set_meta("openable_index", index)
	body.add_child(shape_node)
	mesh_node.add_child(body)


func _update_body_availability() -> void:
	if body_action_button != null:
		var has_any := not door_nodes.is_empty() or not hood_nodes.is_empty() or not trunk_nodes.is_empty()
		body_action_button.visible = has_any
		if not has_any:
			body_action_button.collision_layer = 0
		_layout_action_buttons()
	_update_body_ui()


func _update_body_ui() -> void:
	if body_root == null:
		return
	if body_doors_button != null:
		body_doors_button.visible = not door_nodes.is_empty()
		body_doors_label.text = "Закрыть двери" if doors_open else "Открыть двери"
	if body_hood_button != null:
		body_hood_button.visible = not hood_nodes.is_empty()
		body_hood_label.text = "Закрыть капот" if hood_open else "Открыть капот"
	if body_trunk_button != null:
		body_trunk_button.visible = not trunk_nodes.is_empty()
		body_trunk_label.text = "Закрыть багажник" if trunk_open else "Открыть багажник"


func _toggle_doors() -> void:
	if door_nodes.is_empty():
		return
	doors_open = not doors_open
	for door in door_nodes:
		door["open"] = doors_open
		door["target"] = float(door["base"]) + (float(door["angle"]) if doors_open else 0.0)
	_update_body_ui()
	_update_hint()


func _toggle_door(index: int) -> void:
	if index < 0 or index >= door_nodes.size():
		return
	var door: Dictionary = door_nodes[index]
	var is_open := not bool(door.get("open", false))
	door["open"] = is_open
	door["target"] = float(door["base"]) + (float(door["angle"]) if is_open else 0.0)
	doors_open = false
	for entry in door_nodes:
		if bool(entry.get("open", false)):
			doors_open = true
			break
	_update_body_ui()
	_update_hint()


func _toggle_hood() -> void:
	if hood_nodes.is_empty():
		return
	hood_open = not hood_open
	for panel in hood_nodes:
		panel["target"] = float(panel["base"]) + (float(panel["angle"]) if hood_open else 0.0)
	_update_body_ui()
	_update_hint()


func _toggle_trunk() -> void:
	if trunk_nodes.is_empty():
		return
	trunk_open = not trunk_open
	for panel in trunk_nodes:
		panel["target"] = float(panel["base"]) + (float(panel["angle"]) if trunk_open else 0.0)
	_update_body_ui()
	_update_hint()


func _toggle_car_part(kind: String, index: int) -> void:
	if kind == "door":
		_toggle_door(index)
	elif kind == "hood":
		_toggle_hood()
	elif kind == "trunk":
		_toggle_trunk()


func _update_doors(delta: float) -> void:
	for door in door_nodes:
		var node: Node3D = door["node"]
		node.rotation.y = lerp_angle(node.rotation.y, float(door["target"]), 1.0 - exp(-10.0 * delta))
	for panel in hood_nodes:
		var hood_node: Node3D = panel["node"]
		hood_node.rotation.x = lerp_angle(hood_node.rotation.x, float(panel["target"]), 1.0 - exp(-8.0 * delta))
	for panel in trunk_nodes:
		var trunk_node: Node3D = panel["node"]
		trunk_node.rotation.x = lerp_angle(trunk_node.rotation.x, float(panel["target"]), 1.0 - exp(-8.0 * delta))


func _setup_rays() -> void:
	left_ray = _make_ray(left_controller)
	left_beam = _make_beam(left_ray)
	right_ray = _make_ray(right_controller)
	right_beam = _make_beam(right_ray)
	_make_hand_brick(left_controller)
	_make_hand_brick(right_controller)


# A plain brick on each hand, drawn on the pointer layer: it shows where the
# hand sits relative to the menu, the cars and the beam while everything moves.
func _make_hand_brick(controller: XRController3D) -> MeshInstance3D:
	var brick := MeshInstance3D.new()
	brick.name = "HandBrick"
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.05, 0.11)
	brick.mesh = box
	var brick_mat := _make_ui_material(Color(0.45, 0.8, 1.0, 0.55), true)
	brick_mat.no_depth_test = true
	brick_mat.render_priority = 20
	brick.material_override = brick_mat
	brick.position = Vector3(0.0, 0.01, 0.02)
	controller.add_child(brick)
	return brick


func _make_ray(controller: XRController3D) -> RayCast3D:
	var ray := RayCast3D.new()
	ray.name = "UIRay"
	ray.target_position = Vector3(0, 0, -POINTER_RANGE)
	ray.collision_mask = 1 | PART_HIT_LAYER
	ray.collide_with_areas = true
	ray.collide_with_bodies = true
	controller.add_child(ray)
	return ray


func _make_beam(ray: RayCast3D) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.003, 0.003, 1.0)
	beam.mesh = box
	# Render layers, top to bottom: pointer beam (20), menu GUI (9-12), cars.
	# The beam ignores depth and draws last so it is never hidden by the menu.
	var beam_mat := _make_ui_material(Color(0.45, 0.8, 1.0, 0.75), true)
	beam_mat.no_depth_test = true
	beam_mat.render_priority = 20
	beam.material_override = beam_mat
	beam.position = Vector3(0, 0, -2.0)
	beam.scale = Vector3(1, 1, 4.0)
	ray.add_child(beam)
	return beam


func _update_ray_masks() -> void:
	# The pointer stops on the nearest surface of both interactive layers: the
	# menu GUI (1) and the car parts (2). Rendering keeps the beam on top of
	# the menu, and the menu on top of the cars.
	var mask := 1 | PART_HIT_LAYER
	if left_ray != null:
		left_ray.collision_mask = mask
	if right_ray != null:
		right_ray.collision_mask = mask


func _update_pointer(ray: RayCast3D, beam: MeshInstance3D) -> void:
	if ray == null or beam == null:
		return
	ray.force_raycast_update()
	var length := POINTER_RANGE
	if ray.is_colliding():
		length = clampf(ray.global_position.distance_to(ray.get_collision_point()), 0.05, POINTER_RANGE)
	beam.scale = Vector3(1, 1, length)
	beam.position = Vector3(0, 0, -length * 0.5)


func _pointer_on_openable(ray: RayCast3D) -> bool:
	if ray == null or not ray.is_colliding():
		return false
	var collider := ray.get_collider()
	return collider != null and collider.has_meta("openable_kind")


func _build_palette() -> void:
	palette_root = Node3D.new()
	palette_root.name = "Menu"
	palette_root.position = menu_anchor
	camera.add_child(palette_root)

	_add_pegboard_panel(palette_root, Vector2(1.06, 0.46), -0.05, menu_buttons)

	# Active cars row: one button per car currently in the row, so the menu can
	# switch the active car while the name plates hide behind the GUI.
	var act_btn_w := 0.15
	var act_btn_h := 0.045
	var act_gap := 0.015
	var act_total := float(MAX_CARS) * act_btn_w + float(MAX_CARS - 1) * act_gap
	var act_x := -act_total * 0.5 + act_btn_w * 0.5
	for i in range(MAX_CARS):
		var act_button := _make_ui_button("ActiveCar_%d" % i, Vector2(act_btn_w, act_btn_h), Color(0.16, 0.2, 0.26, 1.0))
		act_button.position = Vector3(act_x + float(i) * (act_btn_w + act_gap), 0.115, 0.0)
		var act_label := _add_button_label(act_button, "", 18)
		palette_root.add_child(act_button)
		menu_buttons.append(act_button)
		active_car_buttons.append(act_button)
		active_car_labels.append(act_label)
		act_x += act_btn_w + act_gap
	active_highlight = _make_highlight(Vector3(act_btn_w + 0.012, act_btn_h + 0.012, 0.002))

	# Car selection row.
	var car_btn_w := 0.12
	var car_btn_h := 0.05
	var car_gap := 0.012
	var car_total := float(cars.size()) * car_btn_w + float(cars.size() - 1) * car_gap
	var car_x0 := -car_total * 0.5 + car_btn_w * 0.5
	var car_y := 0.055
	for i in range(cars.size()):
		var button := _make_ui_button("Car_%d" % i, Vector2(car_btn_w, car_btn_h), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(car_x0 + float(i) * (car_btn_w + car_gap), car_y, 0.0)
		_add_button_label(button, str(cars[i].get("short", "Car")), 24)
		palette_root.add_child(button)
		car_buttons.append(button)
		menu_buttons.append(button)

	# Scale presets. Swatches, saturation and finish live on the paint page now.
	var scale_btn_w := 0.10
	var scale_btn_h := 0.05
	var scale_gap := 0.014
	var scale_total := float(scale_labels.size()) * scale_btn_w + float(scale_labels.size() - 1) * scale_gap
	var scale_x0 := -scale_total * 0.5 + scale_btn_w * 0.5
	var scale_y := -0.01
	for i in range(scale_labels.size()):
		var button := _make_ui_button("Scale_%d" % i, Vector2(scale_btn_w, scale_btn_h), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(scale_x0 + float(i) * (scale_btn_w + scale_gap), scale_y, 0.0)
		_add_button_label(button, str(scale_labels[i]))
		palette_root.add_child(button)
		scale_buttons.append(button)
		menu_buttons.append(button)

	# Sub-page navigation tiles: paint, features, body panels, tuning, garage.
	var nav_defs: Array = [
		{"name": "PaintOpen", "text": "Окраска"},
		{"name": "FeatOpen", "text": "Фичи"},
		{"name": "BodyOpen", "text": "Кузов"},
		{"name": "TuneOpen", "text": "Тюнинг"},
		{"name": "GarageOpen", "text": "Гараж"},
		{"name": "DataOpen", "text": "Данные"},
	]
	var nav_w := 0.14
	var nav_gap := 0.012
	var nav_x := -(nav_w * float(nav_defs.size()) + nav_gap * float(nav_defs.size() - 1)) * 0.5 + nav_w * 0.5
	for nd in nav_defs:
		var nav_button := _make_ui_button(str(nd["name"]), Vector2(nav_w, 0.045), Color(0.15, 0.22, 0.3, 1.0))
		nav_button.position = Vector3(nav_x, -0.075, 0.0)
		var nav_label := _add_button_label(nav_button, str(nd["text"]), 20)
		if str(nd["name"]) == "DataOpen":
			data_button_label = nav_label
		palette_root.add_child(nav_button)
		menu_buttons.append(nav_button)
		nav_x += nav_w + nav_gap

	# Action buttons: floor calibration, start, reset, close.
	var actions: Array = [
		{"name": "PhysicsToggle", "text": "Гравитация: выкл", "w": 0.20},
		{"name": "VRRoomToggle", "text": "VR: выкл", "w": 0.12},
		{"name": "CalibOpen", "text": "Калибровка", "w": 0.15},
		{"name": "StartStop", "text": "Рейс", "w": 0.085},
		{"name": "ResetCar", "text": "Сброс", "w": 0.085},
		{"name": "CloseMenu", "text": "Закрыть", "w": 0.085},
	]
	action_buttons.clear()
	for a in actions:
		var w := float(a["w"])
		var button := _make_ui_button(str(a["name"]), Vector2(w, 0.05), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(0.0, -0.155, 0.0)
		var action_label := _add_button_label(button, str(a["text"]), 22)
		if str(a["name"]) == "StartStop":
			start_stop_label = action_label
		if str(a["name"]) == "PhysicsToggle":
			physics_toggle_label = action_label
		if str(a["name"]) == "VRRoomToggle":
			vr_toggle_label = action_label
		if str(a["name"]) == "BodyOpen":
			body_action_button = button
		palette_root.add_child(button)
		menu_buttons.append(button)
		action_buttons.append({"button": button, "width": w})
	_layout_action_buttons()

	# Detach the menu from the view, or pin it back to the view.
	menu_pin_button = _make_ui_button("MenuPin", Vector2(0.24, 0.04), Color(0.15, 0.27, 0.22, 1.0))
	menu_pin_button.position = Vector3(-0.26, -0.215, 0.0)
	menu_pin_label = _add_button_label(menu_pin_button, "Открепить", 20)
	palette_root.add_child(menu_pin_button)
	menu_buttons.append(menu_pin_button)

	# Developer credit / contact button (opens Telegram).
	var dev_button := _make_ui_button("DeveloperTelegram", Vector2(0.40, 0.04), Color(0.10, 0.17, 0.26, 1.0))
	dev_button.position = Vector3(0.16, -0.215, 0.0)
	_add_button_label(dev_button, "Разработчик: Телеграмм " + DEVELOPER_TELEGRAM, 20)
	palette_root.add_child(dev_button)
	menu_buttons.append(dev_button)

	scale_highlight = _make_highlight(Vector3(scale_btn_w + 0.012, scale_btn_h + 0.012, 0.002))
	car_highlight = _make_highlight(Vector3(car_btn_w + 0.012, car_btn_h + 0.012, 0.002))
	_update_palette_highlight()
	_update_physics_label()
	_update_vr_label()
	_update_data_button_label()


# Garage sub-page: spawn extra cars of a chosen model into the row beside the
# first one, manage the row and toggle the floor attachment.
func _build_spawn_ui() -> void:
	spawn_root = Node3D.new()
	spawn_root.name = "GaragePanel"
	spawn_root.position = menu_anchor
	camera.add_child(spawn_root)

	_add_pegboard_panel(spawn_root, Vector2(1.06, 0.30), -0.045, spawn_buttons)
	_make_ui_label(spawn_root, "Гараж", 26, Vector3(0.0, 0.075, 0.006), 0.0007, Color(1, 1, 1, 0.95))

	# One spawn button per model: tapping adds that car to the row.
	var sp_w := 0.12
	var sp_h := 0.045
	var sp_gap := 0.012
	var sp_total := float(cars.size()) * sp_w + float(cars.size() - 1) * sp_gap
	var sp_x := -sp_total * 0.5 + sp_w * 0.5
	for i in range(cars.size()):
		var button := _make_ui_button("SpawnCar_%d" % i, Vector2(sp_w, sp_h), Color(0.16, 0.2, 0.26, 1.0))
		button.position = Vector3(sp_x, 0.02, 0.0)
		_add_button_label(button, "+ " + str(cars[i].get("short", "Car")), 20)
		spawn_root.add_child(button)
		spawn_buttons.append(button)
		sp_x += sp_w + sp_gap

	var gar_defs: Array = [
		{"name": "GarageRemove", "text": "Убрать", "w": 0.16},
		{"name": "GarageRow", "text": "Ряд", "w": 0.16},
		{"name": "GarageBack", "text": "Назад", "w": 0.16},
	]
	var gar_gap := 0.014
	var gar_total := gar_gap * float(gar_defs.size() - 1)
	for gd in gar_defs:
		gar_total += float(gd["w"])
	var gar_x := -gar_total * 0.5
	for gd in gar_defs:
		var gw := float(gd["w"])
		var gbutton := _make_ui_button(str(gd["name"]), Vector2(gw, 0.045), Color(0.14, 0.16, 0.2, 1.0))
		gbutton.position = Vector3(gar_x + gw * 0.5, -0.05, 0.0)
		_add_button_label(gbutton, str(gd["text"]), 18)
		spawn_root.add_child(gbutton)
		spawn_buttons.append(gbutton)
		gar_x += gw + gar_gap


func _build_paint_ui() -> void:
	paint_root = Node3D.new()
	paint_root.name = "PaintPanel"
	paint_root.position = menu_anchor + Vector3(0.0, 0.01, 0.0)
	camera.add_child(paint_root)

	_add_pegboard_panel(paint_root, Vector2(1.06, 0.92), -0.105, paint_buttons)

	_make_ui_label(paint_root, "Цвет и покрытие", 28, Vector3(0.0, 0.31, 0.006), 0.0007, Color(1, 1, 1, 0.95))

	# Quick colour swatches (moved from the main page).
	var swatch_w := 0.045
	var swatch_h := 0.045
	var swatch_gap := 0.007
	var swatch_total := float(colors.size()) * swatch_w + float(colors.size() - 1) * swatch_gap
	var swatch_x0 := -swatch_total * 0.5 + swatch_w * 0.5
	for i in range(colors.size()):
		var color_i: Color = colors[i]
		var swatch_button := _make_ui_button("Color_%d" % i, Vector2(swatch_w, swatch_h), color_i)
		swatch_button.position = Vector3(swatch_x0 + float(i) * (swatch_w + swatch_gap), 0.255, 0.0)
		paint_root.add_child(swatch_button)
		swatch_buttons.append(swatch_button)
		paint_buttons.append(swatch_button)
	swatch_highlight = _make_highlight(Vector3(swatch_w + 0.012, swatch_h + 0.012, 0.002), paint_root)

	paint_name_label = _make_ui_label(paint_root, "Пресет", 22, Vector3(0.24, 0.205, 0.006), 0.00065, Color(1, 1, 1, 0.95))

	var preview_border := MeshInstance3D.new()
	var border_box := BoxMesh.new()
	border_box.size = Vector3(0.185, 0.095, 0.004)
	preview_border.mesh = border_box
	preview_border.material_override = _make_ui_material(Color(0.85, 0.87, 0.9, 1.0), false)
	preview_border.position = Vector3(0.24, 0.135, 0.002)
	paint_root.add_child(preview_border)

	var preview := MeshInstance3D.new()
	var preview_box := BoxMesh.new()
	preview_box.size = Vector3(0.171, 0.081, 0.005)
	preview.mesh = preview_box
	paint_color_preview_mat = _make_ui_material(Color.WHITE, false)
	preview.material_override = paint_color_preview_mat
	preview.position = Vector3(0.24, 0.135, 0.006)
	paint_root.add_child(preview)

	var wheel := Node3D.new()
	wheel.name = "PaintWheel"
	wheel.position = Vector3(paint_wheel_center.x, paint_wheel_center.y, 0.0)
	paint_root.add_child(wheel)

	var wheel_mesh := MeshInstance3D.new()
	var wheel_quad := QuadMesh.new()
	wheel_quad.size = Vector2(paint_wheel_radius * 2.0, paint_wheel_radius * 2.0)
	wheel_mesh.mesh = wheel_quad
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wheel_mat.albedo_texture = load("res://textures/color_wheel.png")
	wheel_mat.albedo_color = Color.WHITE
	wheel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wheel_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wheel_mesh.material_override = wheel_mat
	wheel_mesh.position = Vector3(0.0, 0.0, 0.004)
	wheel.add_child(wheel_mesh)

	var wheel_body := StaticBody3D.new()
	wheel_body.name = "PaintWheelPick"
	var wheel_shape := BoxShape3D.new()
	wheel_shape.size = Vector3(paint_wheel_radius * 2.0, paint_wheel_radius * 2.0, 0.02)
	var wheel_col := CollisionShape3D.new()
	wheel_col.shape = wheel_shape
	wheel_body.add_child(wheel_col)
	wheel.add_child(wheel_body)
	paint_buttons.append(wheel_body)

	paint_wheel_marker = MeshInstance3D.new()
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.007
	marker_mesh.height = 0.014
	marker_mesh.radial_segments = 12
	marker_mesh.rings = 6
	paint_wheel_marker.mesh = marker_mesh
	paint_wheel_marker.material_override = _make_ui_material(Color(1, 1, 1, 1), false)
	paint_wheel_marker.position = Vector3(0.0, 0.0, 0.016)
	wheel.add_child(paint_wheel_marker)

	_make_ui_label(paint_root, "Темнее — ярче", 20, Vector3(paint_value_center.x, paint_value_center.y - 0.042, 0.006), 0.00062, Color(1, 1, 1, 0.95))

	var value_mesh := MeshInstance3D.new()
	var value_quad := QuadMesh.new()
	value_quad.size = Vector2(paint_value_width, 0.042)
	value_mesh.mesh = value_quad
	var value_shader := Shader.new()
	value_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;
uniform float hue = 0.0;
uniform float sat = 0.85;
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void fragment() {
	float v = mix(0.05, 1.0, UV.x);
	ALBEDO = hsv2rgb(vec3(hue, sat, v));
	// Write ALPHA so the bar goes to the transparent pass and stays over the car.
	ALPHA = 1.0;
}
"""
	paint_value_mat = ShaderMaterial.new()
	paint_value_mat.shader = value_shader
	value_mesh.material_override = paint_value_mat
	value_mesh.position = Vector3(paint_value_center.x, paint_value_center.y, 0.004)
	paint_root.add_child(value_mesh)

	var value_body := StaticBody3D.new()
	value_body.name = "PaintValuePick"
	var value_shape := BoxShape3D.new()
	value_shape.size = Vector3(paint_value_width + 0.02, 0.06, 0.02)
	var value_col := CollisionShape3D.new()
	value_col.shape = value_shape
	value_body.add_child(value_col)
	value_body.position = Vector3(paint_value_center.x, paint_value_center.y, 0.0)
	paint_root.add_child(value_body)
	paint_buttons.append(value_body)

	paint_value_marker = MeshInstance3D.new()
	var vmarker_box := BoxMesh.new()
	vmarker_box.size = Vector3(0.008, 0.052, 0.006)
	paint_value_marker.mesh = vmarker_box
	paint_value_marker.material_override = _make_ui_material(Color(1, 1, 1, 1), false)
	paint_value_marker.position = Vector3(paint_value_center.x, paint_value_center.y, 0.016)
	paint_root.add_child(paint_value_marker)

	# Saturation row (moved from the main page).
	_make_ui_label(paint_root, "Насыщенность", 18, Vector3(0.0, -0.055, 0.006), 0.00055, Color(1, 1, 1, 0.85))
	var sat_btn_w := 0.09
	var sat_btn_h := 0.045
	var sat_gap := 0.012
	var sat_total := float(saturation_labels.size()) * sat_btn_w + float(saturation_labels.size() - 1) * sat_gap
	var sat_x0 := -sat_total * 0.5 + sat_btn_w * 0.5
	for i in range(saturation_labels.size()):
		var sat_button := _make_ui_button("Sat_%d" % i, Vector2(sat_btn_w, sat_btn_h), Color(0.14, 0.16, 0.2, 1.0))
		sat_button.position = Vector3(sat_x0 + float(i) * (sat_btn_w + sat_gap), -0.095, 0.0)
		_add_button_label(sat_button, str(saturation_labels[i]), 26)
		paint_root.add_child(sat_button)
		sat_buttons.append(sat_button)
		paint_buttons.append(sat_button)
	sat_highlight = _make_highlight(Vector3(sat_btn_w + 0.012, sat_btn_h + 0.012, 0.002), paint_root)

	_make_ui_label(paint_root, "Покрытие", 18, Vector3(0.0, -0.145, 0.006), 0.00055, Color(1, 1, 1, 0.85))
	var finish_w := 0.12
	var finish_h := 0.04
	var finish_gap := 0.01
	var finish_total := finish_w * finish_labels.size() + finish_gap * (finish_labels.size() - 1)
	var finish_x0 := -finish_total * 0.5 + finish_w * 0.5
	for i in range(finish_labels.size()):
		var button := _make_ui_button("PaintFinish_%d" % i, Vector2(finish_w, finish_h), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(finish_x0 + float(i) * (finish_w + finish_gap), -0.185, 0.0)
		_add_button_label(button, str(finish_labels[i]), 20)
		paint_root.add_child(button)
		paint_finish_buttons.append(button)
		paint_buttons.append(button)
	paint_finish_highlight = _make_highlight(Vector3(finish_w + 0.008, 0.052, 0.002), paint_root)

	_make_ui_label(paint_root, "Пресеты", 18, Vector3(0.0, -0.24, 0.006), 0.00055, Color(1, 1, 1, 0.85))
	var preset_w := 0.14
	var preset_h := 0.04
	var preset_gap := 0.012
	var preset_total := preset_w * paint_presets.size() + preset_gap * (paint_presets.size() - 1)
	var preset_x0 := -preset_total * 0.5 + preset_w * 0.5
	for i in range(paint_presets.size()):
		var preset: Dictionary = paint_presets[i]
		var preset_color: Color = preset["color"]
		var button := _make_ui_button("PaintPreset_%d" % i, Vector2(preset_w, preset_h), preset_color)
		button.position = Vector3(preset_x0 + float(i) * (preset_w + preset_gap), -0.28, 0.0)
		var preset_label := _add_button_label(button, str(preset["name"]), 18)
		if preset_color.get_luminance() > 0.52:
			preset_label.modulate = Color(0.05, 0.05, 0.06, 1.0)
		paint_root.add_child(button)
		paint_preset_buttons.append(button)
		paint_buttons.append(button)

	# Full-look packages: colour + finish + tint + chrome + headlights at once.
	_make_ui_label(paint_root, "Комплекты", 18, Vector3(0.0, -0.335, 0.006), 0.00055, Color(1, 1, 1, 0.85))
	var pack_w := 0.155
	var pack_h := 0.04
	var pack_gap := 0.012
	var pack_total := pack_w * float(paint_packages.size()) + pack_gap * float(paint_packages.size() - 1)
	var pack_x0 := -pack_total * 0.5 + pack_w * 0.5
	for i in range(paint_packages.size()):
		var pack: Dictionary = paint_packages[i]
		var pack_button := _make_ui_button("Pack_%d" % i, Vector2(pack_w, pack_h), Color(0.14, 0.16, 0.2, 1.0))
		pack_button.position = Vector3(pack_x0 + float(i) * (pack_w + pack_gap), -0.375, 0.0)
		_add_button_label(pack_button, str(pack["name"]), 18)
		paint_root.add_child(pack_button)
		paint_buttons.append(pack_button)

	# Interior trim presets: leather and interior plastics recoloured at once.
	_make_ui_label(paint_root, "Салон", 18, Vector3(0.0, -0.43, 0.006), 0.00055, Color(1, 1, 1, 0.85))
	var int_w := 0.15
	var int_h := 0.04
	var int_gap := 0.012
	var int_total := int_w * float(interior_presets.size()) + int_gap * float(interior_presets.size() - 1)
	var int_x0 := -int_total * 0.5 + int_w * 0.5
	for i in range(interior_presets.size()):
		var int_button := _make_ui_button("InteriorPreset_%d" % i, Vector2(int_w, int_h), Color(0.14, 0.16, 0.2, 1.0))
		int_button.position = Vector3(int_x0 + float(i) * (int_w + int_gap), -0.47, 0.0)
		_add_button_label(int_button, str(interior_presets[i]["name"]), 18)
		paint_root.add_child(int_button)
		paint_buttons.append(int_button)

	var back_button := _make_ui_button("PaintBack", Vector2(0.15, 0.04), Color(0.14, 0.16, 0.2, 1.0))
	back_button.position = Vector3(-0.13, -0.525, 0.0)
	_add_button_label(back_button, "Назад", 22)
	paint_root.add_child(back_button)
	paint_buttons.append(back_button)

	var reset_button := _make_ui_button("PaintReset", Vector2(0.15, 0.04), Color(0.14, 0.16, 0.2, 1.0))
	reset_button.position = Vector3(0.13, -0.525, 0.0)
	_add_button_label(reset_button, "Сброс", 22)
	paint_root.add_child(reset_button)
	paint_buttons.append(reset_button)

	paint_root.visible = false
	_refresh_paint_ui()


func _build_body_ui() -> void:
	body_root = Node3D.new()
	body_root.name = "BodyPanel"
	body_root.position = menu_anchor
	camera.add_child(body_root)

	_add_pegboard_panel(body_root, Vector2(0.68, 0.41), -0.01, body_buttons)

	_make_ui_label(body_root, "Кузов", 28, Vector3(0.0, 0.125, 0.006), 0.0007, Color(1, 1, 1, 0.95))

	body_doors_button = _make_ui_button("BodyDoors", Vector2(0.46, 0.046), Color(0.14, 0.16, 0.2, 1.0))
	body_doors_button.position = Vector3(0.0, 0.065, 0.0)
	body_doors_label = _add_button_label(body_doors_button, "Открыть двери", 22)
	body_root.add_child(body_doors_button)
	body_buttons.append(body_doors_button)

	body_hood_button = _make_ui_button("BodyHood", Vector2(0.46, 0.046), Color(0.14, 0.16, 0.2, 1.0))
	body_hood_button.position = Vector3(0.0, 0.005, 0.0)
	body_hood_label = _add_button_label(body_hood_button, "Открыть капот", 22)
	body_root.add_child(body_hood_button)
	body_buttons.append(body_hood_button)

	body_trunk_button = _make_ui_button("BodyTrunk", Vector2(0.46, 0.046), Color(0.14, 0.16, 0.2, 1.0))
	body_trunk_button.position = Vector3(0.0, -0.055, 0.0)
	body_trunk_label = _add_button_label(body_trunk_button, "Открыть багажник", 22)
	body_root.add_child(body_trunk_button)
	body_buttons.append(body_trunk_button)

	var back_button := _make_ui_button("BodyBack", Vector2(0.16, 0.04), Color(0.14, 0.16, 0.2, 1.0))
	back_button.position = Vector3(0.0, -0.125, 0.0)
	_add_button_label(back_button, "Назад", 22)
	body_root.add_child(back_button)
	body_buttons.append(back_button)

	body_root.visible = false
	_update_body_ui()


func _build_features_ui() -> void:
	feat_root = Node3D.new()
	feat_root.name = "FeaturesPanel"
	feat_root.position = menu_anchor
	camera.add_child(feat_root)

	_add_pegboard_panel(feat_root, Vector2(0.96, 0.22), 0.0, feat_buttons)
	_make_ui_label(feat_root, "Фичи", 24, Vector3(0.0, 0.075, 0.006), 0.00065, Color(1, 1, 1, 0.95))

	# Appearance extras: headlights, tint, chrome delete, env brightness,
	# colour A/B compare and the showroom turntable.
	var feat_defs: Array = [
		{"name": "FeatHeadlights", "w": 0.125},
		{"name": "FeatTint", "w": 0.115},
		{"name": "FeatChrome", "w": 0.125},
		{"name": "FeatEnv", "w": 0.11},
		{"name": "FeatAB", "w": 0.08},
		{"name": "FeatTurntable", "w": 0.125},
	]
	var feat_gap := 0.008
	var feat_total := feat_gap * float(feat_defs.size() - 1)
	for fd in feat_defs:
		feat_total += float(fd["w"])
	var feat_x := -feat_total * 0.5
	for fd in feat_defs:
		var fw := float(fd["w"])
		var fbutton := _make_ui_button(str(fd["name"]), Vector2(fw, 0.042), Color(0.14, 0.16, 0.2, 1.0))
		fbutton.position = Vector3(feat_x + fw * 0.5, 0.01, 0.0)
		feature_labels[str(fd["name"])] = _add_button_label(fbutton, "", 16)
		feat_root.add_child(fbutton)
		feat_buttons.append(fbutton)
		feat_x += fw + feat_gap
	_update_feature_labels()

	var back_button := _make_ui_button("FeatBack", Vector2(0.16, 0.04), Color(0.14, 0.16, 0.2, 1.0))
	back_button.position = Vector3(0.0, -0.065, 0.0)
	_add_button_label(back_button, "Назад", 22)
	feat_root.add_child(back_button)
	feat_buttons.append(back_button)

	feat_root.visible = false


func _make_pegboard_texture(width_m: float, height_m: float) -> ImageTexture:
	var key := "%.3f:%.3f" % [width_m, height_m]
	if pegboard_material_cache.has(key):
		return pegboard_material_cache[key]
	var tex_w := 512
	var tex_h := maxi(128, int(round(float(tex_w) * height_m / width_m)))
	var img := Image.create(tex_w, tex_h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(round(width_m * 10000.0 + height_m * 100.0))
	var px_per_m := float(tex_w) / width_m
	var spacing := 0.05
	var margin := 0.027
	var hole_radius := 0.0062
	for y in range(tex_h):
		for x in range(tex_w):
			var xm := (float(x) + 0.5) / px_per_m
			var ym := (float(y) + 0.5) / px_per_m
			var grain := sin(xm * 24.0 + sin(ym * 7.0) * 1.6) * 0.012
			var speckle := rng.randf_range(-0.016, 0.016)
			var c := Color(
				0.22 + grain + speckle,
				0.16 + grain * 0.85 + speckle * 0.85,
				0.11 + grain * 0.7 + speckle * 0.7,
				1.0
			)
			var gx := int(round((xm - margin) / spacing))
			var gy := int(round((ym - margin) / spacing))
			var cx := margin + float(gx) * spacing
			var cy := margin + float(gy) * spacing
			var dist := sqrt((xm - cx) * (xm - cx) + (ym - cy) * (ym - cy))
			if dist <= hole_radius:
				c = Color(0.015, 0.011, 0.008, 1.0)
			elif dist <= hole_radius + 0.0013:
				c = c.lightened(0.22)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	pegboard_material_cache[key] = tex
	return tex


func _make_pegboard_material(width_m: float, height_m: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _make_pegboard_texture(width_m, height_m)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return mat


func _add_ui_box(parent: Node3D, box_size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mesh_instance.mesh = box
	mesh_instance.material_override = _make_ui_material(color, false)
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_wire_hook(root: Node3D, x: float, y: float) -> void:
	var metal := _make_ui_material(Color(0.58, 0.59, 0.63, 1.0), false)
	var peg := MeshInstance3D.new()
	var peg_cyl := CylinderMesh.new()
	peg_cyl.top_radius = 0.0018
	peg_cyl.bottom_radius = 0.0018
	peg_cyl.height = 0.034
	peg_cyl.radial_segments = 8
	peg_cyl.rings = 1
	peg.mesh = peg_cyl
	peg.material_override = metal
	peg.position = Vector3(x, y, -0.002)
	peg.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(peg)

	var tip := MeshInstance3D.new()
	var tip_cyl := CylinderMesh.new()
	tip_cyl.top_radius = 0.0018
	tip_cyl.bottom_radius = 0.0018
	tip_cyl.height = 0.017
	tip_cyl.radial_segments = 8
	tip_cyl.rings = 1
	tip.mesh = tip_cyl
	tip.material_override = metal
	tip.position = Vector3(x, y + 0.008, 0.015)
	root.add_child(tip)


func _add_pegboard_panel(root: Node3D, board_size: Vector2, center_y: float, button_list: Array) -> void:
	var board := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = board_size
	board.mesh = quad
	board.material_override = _make_pegboard_material(board_size.x, board_size.y)
	board.position = Vector3(0.0, center_y, -0.02)
	root.add_child(board)
	_add_menu_panel_collider(root, board_size, center_y, button_list)

	var border := 0.012
	var frame_color := Color(0.20, 0.21, 0.23, 1.0)
	var z := -0.012
	_add_ui_box(root, Vector3(board_size.x + border * 2.0, border, 0.02),
		Vector3(0.0, center_y + board_size.y * 0.5 + border * 0.5, z), frame_color)
	_add_ui_box(root, Vector3(board_size.x + border * 2.0, border, 0.02),
		Vector3(0.0, center_y - board_size.y * 0.5 - border * 0.5, z), frame_color)
	_add_ui_box(root, Vector3(border, board_size.y, 0.02),
		Vector3(-board_size.x * 0.5 - border * 0.5, center_y, z), frame_color)
	_add_ui_box(root, Vector3(border, board_size.y, 0.02),
		Vector3(board_size.x * 0.5 + border * 0.5, center_y, z), frame_color)

	var bolt_mat := _make_ui_material(Color(0.50, 0.51, 0.55, 1.0), false)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var bolt := MeshInstance3D.new()
			var bolt_cyl := CylinderMesh.new()
			bolt_cyl.top_radius = 0.0065
			bolt_cyl.bottom_radius = 0.0065
			bolt_cyl.height = 0.009
			bolt_cyl.radial_segments = 12
			bolt_cyl.rings = 1
			bolt.mesh = bolt_cyl
			bolt.material_override = bolt_mat
			bolt.position = Vector3(
				sx * (board_size.x * 0.5 + border * 0.5),
				center_y + sy * (board_size.y * 0.5 + border * 0.5),
				-0.001
			)
			bolt.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			root.add_child(bolt)

	var hook_y := center_y + board_size.y * 0.5 - 0.028
	for sx in [-1.0, 1.0]:
		_add_wire_hook(root, sx * board_size.x * 0.27, hook_y)


func _make_ui_button(button_name: String, size: Vector2, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = button_name
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.02)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

	var rim_instance := MeshInstance3D.new()
	var rim_box := BoxMesh.new()
	rim_box.size = Vector3(size.x + 0.008, size.y + 0.008, 0.006)
	rim_instance.mesh = rim_box
	rim_instance.material_override = _make_ui_material(color.lightened(0.24), false)
	rim_instance.position = Vector3(0.0, 0.0, 0.0015)
	body.add_child(rim_instance)

	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, 0.006)
	mesh_instance.mesh = box
	mesh_instance.material_override = _make_ui_material(color, false)
	mesh_instance.position = Vector3(0.0, 0.0, 0.004)
	body.add_child(mesh_instance)
	return body


func _add_menu_panel_collider(root: Node3D, size: Vector2, center_y: float, button_list: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "MenuPanel"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.012)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	body.position = Vector3(0.0, center_y, -0.02)
	root.add_child(body)
	button_list.append(body)


func _add_button_label(button: StaticBody3D, text: String, font_size: int = 30) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0009
	label.outline_size = 4
	label.modulate = Color(1, 1, 1, 1)
	label.position = Vector3(0.0, 0.0, 0.012)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_child(label)
	return label


func _make_ui_label(parent: Node3D, text: String, font_size: int, pos: Vector3, pixel: float = 0.00065, mod: Color = Color(1, 1, 1, 0.9)) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel
	label.outline_size = 3
	label.modulate = mod
	label.position = pos
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _make_ui_material(color: Color, transparent: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


func _make_highlight(size: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var highlight := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	highlight.name = "MenuHighlight"
	highlight.mesh = box
	highlight.material_override = _make_ui_material(Color(1, 1, 1, 1), false)
	highlight.position = Vector3(0, 0, -0.005)
	if parent == null:
		parent = palette_root
	parent.add_child(highlight)
	return highlight


func _style_menu_material(mat: Material, priority: int) -> void:
	# Menu surfaces live in the transparent queue with the depth test off, so
	# the panel is always drawn over the car even up close. The render priority
	# keeps the layers in order: board 9, highlight 10, buttons 11, text 12.
	if mat is BaseMaterial3D:
		var b := mat as BaseMaterial3D
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.no_depth_test = true
	mat.render_priority = priority


func _apply_menu_overlay() -> void:
	var roots: Array = [palette_root, paint_root, body_root, feat_root, tuning_root, calibration_root]
	for root in roots:
		if root == null:
			continue
		_style_menu_root(root)


# Move every menu surface into the transparent queue with depth test off so the
# GUI draws over the car, and order the layers by render priority. Car quick
# panels reuse the same styling when they are built.
func _style_menu_root(root: Node3D) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := mi as MeshInstance3D
		var materials: Array = []
		if mesh_node.material_override != null:
			materials.append(mesh_node.material_override)
		if mesh_node.mesh != null:
			for s in range(mesh_node.mesh.get_surface_count()):
				var mat: Material = mesh_node.mesh.surface_get_material(s)
				if mat != null:
					materials.append(mat)
		var priority := 9
		var parent: Node = mesh_node.get_parent()
		if parent != null and (parent is StaticBody3D or str(parent.name) == "PaintWheel"):
			priority = 11
		elif mesh_node.name == "MenuHighlight":
			priority = 10
		for mat2 in materials:
			if mat2 is ShaderMaterial:
				priority = 11
			_style_menu_material(mat2 as Material, priority)
	for label in root.find_children("*", "Label3D", true, false):
		var lbl := label as Label3D
		lbl.no_depth_test = true
		lbl.render_priority = 12


func _update_palette_highlight() -> void:
	if swatch_highlight != null:
		swatch_highlight.visible = not custom_color_enabled
	if swatch_highlight != null and color_index >= 0 and color_index < swatch_buttons.size():
		var p := swatch_buttons[color_index].position
		swatch_highlight.position = Vector3(p.x, p.y, -0.005)
	if scale_highlight != null and scale_index >= 0 and scale_index < scale_buttons.size():
		var p := scale_buttons[scale_index].position
		scale_highlight.position = Vector3(p.x, p.y, -0.005)
	if car_highlight != null and car_index >= 0 and car_index < car_buttons.size():
		var p := car_buttons[car_index].position
		car_highlight.position = Vector3(p.x, p.y, -0.005)
	if sat_highlight != null and saturation_index >= 0 and saturation_index < sat_buttons.size():
		var p := sat_buttons[saturation_index].position
		sat_highlight.position = Vector3(p.x, p.y, -0.005)
	_update_active_car_row()


# The active cars row mirrors the row of cars: labels track each slot's model,
# empty slots hide, and the highlight follows the selected car.
func _select_active_car(index: int) -> void:
	if index < 0 or index >= car_slots.size():
		return
	var slot: Dictionary = car_slots[index]
	if slot != selected_slot:
		_select_slot(slot)


func _update_active_car_row() -> void:
	var sel_idx := car_slots.find(selected_slot)
	var main_active := menu_open and not calibration_mode and menu_mode == "main"
	for i in range(active_car_buttons.size()):
		var b: StaticBody3D = active_car_buttons[i]
		var shown := i < car_slots.size()
		b.visible = shown
		b.collision_layer = 1 if (shown and main_active) else 0
		if shown:
			var slot: Dictionary = car_slots[i]
			var short_name := str((cars[int(slot["index"])] as Dictionary).get("short", "Car"))
			active_car_labels[i].text = "%d · %s" % [i + 1, short_name]
	if active_highlight != null:
		active_highlight.visible = main_active and sel_idx >= 0 and sel_idx < active_car_buttons.size()
		if active_highlight.visible:
			var p: Vector3 = active_car_buttons[sel_idx].position
			active_highlight.position = Vector3(p.x, p.y, -0.005)


func _click_ray(ray: RayCast3D) -> void:
	if ray == null:
		return
	ray.force_raycast_update()
	if not ray.is_colliding():
		return
	var collider := ray.get_collider()
	if collider == null:
		return
	if collider.has_meta("openable_kind"):
		if not menu_open and not calibration_mode and not drive_mode:
			# Tapping a part of another car selects it first, then toggles the
			# part. With nothing bound a tap simply picks the tapped car up.
			var owner_slot := _find_slot_for_collider(collider)
			if not owner_slot.is_empty():
				var owner_root: Node3D = owner_slot.get("root")
				var can_work: bool = (
					owner_root != null and owner_root.visible
					and (selected_slot.is_empty() or (car_root != null and car_root.visible))
				)
				if can_work:
					if owner_slot != selected_slot:
						_select_slot(owner_slot)
					_toggle_car_part(
						str(collider.get_meta("openable_kind")),
						int(collider.get_meta("openable_index"))
					)
		return
	# Name plates floating over the cars: tapping one selects that car; a
	# second tap on the already selected one lets go of every car.
	var panel_slot := _panel_slot_for_collider(collider)
	if not panel_slot.is_empty():
		if panel_slot == selected_slot:
			_deselect_all()
		else:
			_select_slot(panel_slot)
		return
	var collider_name := str(collider.name)
	if drive_mode and menu_open and collider_name not in ["StartStop", "VRRoomToggle", "CloseMenu", "MenuPin"]:
		# While a race is running the menu is only a small control panel: stop,
		# switch the VR room, close or re-pin it. Car/paint/scale edits would
		# fight the physics car and make the post-race restore ambiguous.
		return
	if collider_name == "PhysicsToggle":
		_set_physics_mode(not physics_mode)
	elif collider_name == "VRRoomToggle":
		_toggle_vr_room()
	elif collider_name == "CalibConfirm":
		_confirm_floor()
	elif collider_name == "CalibUp":
		_nudge_floor(0.05)
	elif collider_name == "CalibDown":
		_nudge_floor(-0.05)
	elif collider_name == "CalibFloor":
		_select_floor_mode("floor")
	elif collider_name == "CalibTable":
		_select_floor_mode("table")
	elif collider_name == "CalibOpen":
		_enter_calibration()
	elif collider_name == "ResetCar":
		_place_pending_cars()
	elif collider_name == "CloseMenu":
		_close_menu()
	elif collider_name == "MenuPin":
		_set_menu_detached(not menu_detached)
	elif collider_name == "StartStop":
		_toggle_drive()
	elif collider_name == "BodyOpen":
		_open_body()
	elif collider_name == "BodyDoors":
		_toggle_doors()
	elif collider_name == "BodyHood":
		_toggle_hood()
	elif collider_name == "BodyTrunk":
		_toggle_trunk()
	elif collider_name == "BodyBack":
		_body_back()
	elif collider_name == "PaintOpen":
		_open_paint()
	elif collider_name == "DataOpen":
		_cycle_car_plates()
	elif collider_name == "PaintBack":
		_paint_back()
	elif collider_name == "FeatOpen":
		_open_features()
	elif collider_name == "FeatBack":
		_features_back()
	elif collider_name == "GarageOpen":
		_open_garage()
	elif collider_name == "GarageBack":
		_garage_back()
	elif collider_name.begins_with("SpawnCar_"):
		_spawn_car(int(collider_name.trim_prefix("SpawnCar_")))
	elif collider_name == "GarageRemove":
		_remove_last_car()
	elif collider_name == "GarageRow":
		_reset_all_cars()
	elif collider_name == "TuneOpen":
		_open_tuning()
	elif collider_name == "PaintReset":
		_reset_paint_color()
	elif collider_name == "PaintWheelPick":
		_pick_color_wheel(ray)
	elif collider_name == "PaintValuePick":
		_pick_color_value(ray)
	elif collider_name.begins_with("PaintFinish_"):
		_set_finish(int(collider_name.trim_prefix("PaintFinish_")))
	elif collider_name.begins_with("PaintPreset_"):
		_set_paint_preset(int(collider_name.trim_prefix("PaintPreset_")))
	elif collider_name == "TuneBack":
		_tuning_back()
	elif collider_name == "TunePrev":
		_tune_group(-1)
	elif collider_name == "TuneNext":
		_tune_group(1)
	elif collider_name.begins_with("TuneOpt_"):
		_set_tuning_option(int(collider_name.trim_prefix("TuneOpt_")))
	elif collider_name.begins_with("Car_"):
		_set_car(int(collider_name.trim_prefix("Car_")))
	elif collider_name.begins_with("ActiveCar_"):
		_select_active_car(int(collider_name.trim_prefix("ActiveCar_")))
	elif collider_name.begins_with("Sat_"):
		_set_saturation(int(collider_name.trim_prefix("Sat_")))
	elif collider_name.begins_with("Color_"):
		_set_color(int(collider_name.trim_prefix("Color_")))
	elif collider_name.begins_with("Scale_"):
		_set_scale(int(collider_name.trim_prefix("Scale_")))
	elif collider_name == "FeatHeadlights":
		_toggle_headlights()
	elif collider_name == "FeatTint":
		_cycle_tint()
	elif collider_name == "FeatChrome":
		_toggle_chrome()
	elif collider_name == "FeatEnv":
		_cycle_env_energy()
	elif collider_name == "FeatAB":
		_toggle_ab()
	elif collider_name == "FeatTurntable":
		_toggle_turntable()
	elif collider_name.begins_with("Pack_"):
		_apply_paint_package(int(collider_name.trim_prefix("Pack_")))
	elif collider_name.begins_with("InteriorPreset_"):
		_set_interior_preset(int(collider_name.trim_prefix("InteriorPreset_")))
	elif collider_name == "DeveloperTelegram":
		_open_developer_telegram()


func _pick_color_wheel(ray: RayCast3D) -> void:
	if paint_root == null:
		return
	var local := paint_root.to_local(ray.get_collision_point())
	var d := Vector2(local.x, local.y) - paint_wheel_center
	if d.length() > paint_wheel_radius:
		return
	var saturation := clampf(d.length() / paint_wheel_radius, 0.0, 1.0)
	var hue := fposmod(atan2(d.y, d.x) / TAU, 1.0)
	_set_custom_wheel(hue, saturation)


func _pick_color_value(ray: RayCast3D) -> void:
	if paint_root == null:
		return
	var local := paint_root.to_local(ray.get_collision_point())
	var t := clampf(
		(local.x - (paint_value_center.x - paint_value_width * 0.5)) / paint_value_width,
		0.0,
		1.0
	)
	_set_custom_value(lerpf(0.05, 1.0, t))


func _set_color(index: int) -> void:
	color_index = clampi(index, 0, colors.size() - 1)
	custom_color_enabled = false
	paint_color_name = "Пресет"
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_update_palette_highlight()
	_refresh_paint_ui()
	_update_hint()


func _set_scale(index: int) -> void:
	scale_index = clampi(index, 0, scale_factors.size() - 1)
	_apply_scale()
	# Keep the slot state in sync immediately: spawning the next car and
	# rebuilding the row read scale_index from the stored state.
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_update_palette_highlight()
	_update_hint()


func _set_car(index: int) -> void:
	if cars.is_empty():
		return
	if drive_mode:
		_stop_drive()
	if selected_slot.is_empty():
		# Nothing bound: pick an existing car of that model if the row has one,
		# otherwise spawn a new one within the row limit.
		for slot in car_slots:
			if int(slot["index"]) == index:
				_select_slot(slot)
				_update_palette_highlight()
				_update_hint()
				return
		if car_slots.size() >= MAX_CARS:
			_update_hint()
			return
	_load_car(clampi(index, 0, cars.size() - 1), true)
	_update_palette_highlight()
	_update_hint()


func _set_saturation(index: int) -> void:
	saturation_index = clampi(index, 0, saturation_levels.size() - 1)
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_update_palette_highlight()
	_refresh_paint_ui()
	_update_hint()


func _set_finish(index: int) -> void:
	finish_index = clampi(index, 0, finish_labels.size() - 1)
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_update_palette_highlight()
	_refresh_paint_ui()
	_update_hint()


func _set_custom_wheel(hue: float, saturation: float) -> void:
	if not custom_color_enabled:
		var base: Color = colors[color_index]
		custom_value = base.v
	custom_hue = fposmod(hue, 1.0)
	custom_sat = clampf(saturation, 0.0, 1.0)
	custom_color_enabled = true
	paint_color_name = "Свой цвет"
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_hint()


func _set_custom_value(value: float) -> void:
	if not custom_color_enabled:
		var base: Color = colors[color_index]
		custom_hue = base.h
		custom_sat = base.s
	custom_value = clampf(value, 0.05, 1.0)
	custom_color_enabled = true
	paint_color_name = "Свой цвет"
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_hint()


func _set_paint_preset(index: int) -> void:
	if index < 0 or index >= paint_presets.size():
		return
	var preset: Dictionary = paint_presets[index]
	var c: Color = preset["color"]
	custom_hue = c.h
	custom_sat = c.s
	custom_value = c.v
	custom_color_enabled = true
	paint_color_name = str(preset["name"])
	saturation_index = saturation_levels.size() - 1
	finish_index = clampi(int(preset["finish"]), 0, finish_labels.size() - 1)
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_hint()


func _reset_paint_color() -> void:
	custom_color_enabled = false
	color_index = 0
	saturation_index = saturation_levels.size() - 1
	finish_index = 0
	paint_color_name = "Пресет"
	_apply_color()
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_hint()


# --- Appearance extras: headlights, tint, chrome delete, env brightness,
# --- A/B compare, turntable and full-look packages.


func _toggle_headlights() -> void:
	headlights_on = not headlights_on
	_apply_headlights()
	_update_feature_labels()
	_update_hint()


func _apply_headlights() -> void:
	for mat in headlight_materials:
		if mat == null or not is_instance_valid(mat):
			continue
		mat.emission_energy_multiplier = HEADLIGHT_EMISSION_ON if headlights_on else 1.0


func _cycle_tint() -> void:
	tint_index = posmod(tint_index + 1, tint_labels.size())
	_apply_tint()
	_update_feature_labels()
	_update_hint()


func _apply_tint() -> void:
	for mat in glass_materials:
		if mat == null or not is_instance_valid(mat):
			continue
		var base: Dictionary = glass_base.get(mat.get_instance_id(), {})
		if base.is_empty():
			continue
		var c: Color = base["albedo"]
		var k := float(TINT_DARKEN[tint_index])
		var tinted := Color(c.r * k, c.g * k, c.b * k, c.a)
		if tint_index > 0:
			tinted.a = maxf(c.a, float(TINT_ALPHA[tint_index]))
		mat.albedo_color = tinted


func _toggle_chrome() -> void:
	chrome_deleted = not chrome_deleted
	_apply_chrome()
	_update_feature_labels()
	_update_hint()


func _apply_chrome() -> void:
	for mat in chrome_materials:
		if mat == null or not is_instance_valid(mat):
			continue
		var base: Dictionary = chrome_base.get(mat.get_instance_id(), {})
		if base.is_empty():
			continue
		if chrome_deleted:
			mat.albedo_color = CHROME_DELETED_COLOR
			mat.metallic = CHROME_DELETED_METALLIC
			mat.roughness = CHROME_DELETED_ROUGHNESS
		else:
			mat.albedo_color = base["albedo"]
			mat.metallic = float(base["metallic"])
			mat.roughness = float(base["roughness"])


func _cycle_env_energy() -> void:
	env_energy_index = posmod(env_energy_index + 1, env_energies.size())
	desktop_env_energy = float(env_energies[env_energy_index])
	_apply_env_energy()
	_update_feature_labels()
	_update_hint()


func _apply_env_energy() -> void:
	var k := desktop_env_energy / 1.5
	if env_sky_mat != null:
		env_sky_mat.energy_multiplier = desktop_env_energy
	if env_sun != null:
		env_sun.light_energy = 1.3 * k
	if env_fill != null:
		env_fill.light_energy = 0.45 * k


func _toggle_ab() -> void:
	if ab_a.is_empty():
		ab_a = _snapshot_color()
		ab_show_b = false
	elif ab_b.is_empty():
		ab_b = _snapshot_color()
		ab_show_b = true
	else:
		ab_show_b = not ab_show_b
		_restore_color(ab_b if ab_show_b else ab_a)
		return
	_update_feature_labels()
	_update_hint()


func _snapshot_color() -> Dictionary:
	return {
		"color_index": color_index,
		"custom_color_enabled": custom_color_enabled,
		"custom_hue": custom_hue,
		"custom_sat": custom_sat,
		"custom_value": custom_value,
		"saturation_index": saturation_index,
		"finish_index": finish_index,
		"paint_color_name": paint_color_name,
	}


func _restore_color(snap: Dictionary) -> void:
	color_index = clampi(int(snap["color_index"]), 0, colors.size() - 1)
	custom_color_enabled = bool(snap["custom_color_enabled"])
	custom_hue = float(snap["custom_hue"])
	custom_sat = clampf(float(snap["custom_sat"]), 0.0, 1.0)
	custom_value = clampf(float(snap["custom_value"]), 0.05, 1.0)
	saturation_index = clampi(int(snap["saturation_index"]), 0, saturation_levels.size() - 1)
	finish_index = clampi(int(snap["finish_index"]), 0, finish_labels.size() - 1)
	paint_color_name = str(snap["paint_color_name"])
	_apply_color()
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_feature_labels()
	_update_hint()


func _toggle_turntable() -> void:
	turntable_on = not turntable_on
	_update_feature_labels()
	_update_hint()


func _apply_paint_package(index: int) -> void:
	if index < 0 or index >= paint_packages.size():
		return
	var pack: Dictionary = paint_packages[index]
	var c: Color = pack["color"]
	custom_hue = c.h
	custom_sat = c.s
	custom_value = c.v
	custom_color_enabled = true
	paint_color_name = str(pack["name"])
	saturation_index = saturation_levels.size() - 1
	finish_index = clampi(int(pack["finish"]), 0, finish_labels.size() - 1)
	tint_index = clampi(int(pack["tint"]), 0, tint_labels.size() - 1)
	chrome_deleted = bool(pack["chrome"])
	headlights_on = bool(pack["lights"])
	_apply_color()
	_apply_tint()
	_apply_chrome()
	_apply_headlights()
	_refresh_paint_ui()
	_update_palette_highlight()
	_update_feature_labels()
	_update_hint()


func _update_feature_labels() -> void:
	if feature_labels.is_empty():
		return
	if feature_labels.has("FeatHeadlights"):
		feature_labels["FeatHeadlights"].text = "Фары: %s" % ("вкл" if headlights_on else "выкл")
	if feature_labels.has("FeatTint"):
		feature_labels["FeatTint"].text = "Тон: %s" % str(tint_labels[tint_index])
	if feature_labels.has("FeatChrome"):
		feature_labels["FeatChrome"].text = "Хром: %s" % ("стёрт" if chrome_deleted else "завод")
	if feature_labels.has("FeatEnv"):
		feature_labels["FeatEnv"].text = "Свет: ×%.1f" % float(env_energies[env_energy_index])
	if feature_labels.has("FeatAB"):
		feature_labels["FeatAB"].text = "A/B" if ab_b.is_empty() else ("A/B:%s" % ("B" if ab_show_b else "A"))
	if feature_labels.has("FeatTurntable"):
		feature_labels["FeatTurntable"].text = "Стол: %s" % ("вкл" if turntable_on else "выкл")


func _set_menu_open(open: bool) -> void:
	var was_open := menu_open
	menu_open = open and not calibration_mode
	if not menu_open or not was_open:
		menu_mode = "main"
	_apply_menu_view()


func _menu_roots() -> Array:
	var roots: Array = []
	if palette_root != null:
		roots.append({"node": palette_root, "offset": Vector3.ZERO})
	if paint_root != null:
		roots.append({"node": paint_root, "offset": Vector3(0.0, 0.01, 0.0)})
	if body_root != null:
		roots.append({"node": body_root, "offset": Vector3.ZERO})
	if feat_root != null:
		roots.append({"node": feat_root, "offset": Vector3.ZERO})
	if tuning_root != null:
		roots.append({"node": tuning_root, "offset": Vector3(0.0, -0.09, 0.0)})
	if spawn_root != null:
		roots.append({"node": spawn_root, "offset": Vector3.ZERO})
	return roots


func _set_menu_detached(detached: bool) -> void:
	if detached == menu_detached:
		return
	menu_drag_side = ""
	if detached:
		if menu_world_anchor == null:
			menu_world_anchor = Node3D.new()
			menu_world_anchor.name = "MenuWorldAnchor"
			add_child(menu_world_anchor)
		# Detaching returns the menu to its place in front of the viewer, not
		# to wherever the wrist was holding it. _menu_eye_anchor retries once
		# the head pose is valid.
		if camera != null:
			menu_world_anchor.global_transform = camera.global_transform \
				* Transform3D(Basis.IDENTITY, menu_anchor)
		menu_eye_anchor_pending = true
		for entry in _menu_roots():
			var node: Node3D = entry["node"]
			if node != null and node.get_parent() != menu_world_anchor:
				node.reparent(menu_world_anchor, true)
		menu_detached = true
	else:
		# Attached: the anchor rides above the left wrist; _update_menu_wrist_anchor
		# moves it every frame, so the roots stay parented to the anchor.
		menu_detached = false
		menu_eye_anchor_pending = false
	_update_menu_pin_label()
	_update_hint()


func _update_menu_pin_label() -> void:
	if menu_pin_label != null:
		menu_pin_label.text = "Прикрепить" if menu_detached else "Открепить"


func _collider_is_menu(collider: Object) -> bool:
	var node := collider as Node
	while node != null:
		if node == palette_root or node == paint_root or node == body_root \
				or node == feat_root or node == tuning_root or node == spawn_root:
			return true
		node = node.get_parent()
	return false


func _update_menu_drag() -> void:
	if not menu_detached or not menu_open or menu_world_anchor == null:
		menu_drag_side = ""
		return
	if menu_drag_side == "":
		for side in ["left", "right"]:
			var controller: XRController3D = left_controller if side == "left" else right_controller
			var ray: RayCast3D = left_ray if side == "left" else right_ray
			if controller == null or ray == null:
				continue
			if controller.get_float("grip") <= 0.5:
				continue
			if ray.is_colliding() and _collider_is_menu(ray.get_collider()):
				menu_drag_side = side
				# Grip grabs the panel rigidly, so it follows the hand rotation.
				menu_drag_ctrl_start = controller.global_transform
				menu_drag_anchor_start_tf = menu_world_anchor.global_transform
				break
	if menu_drag_side == "":
		return
	var active_controller: XRController3D = left_controller if menu_drag_side == "left" else right_controller
	var held := active_controller != null and active_controller.get_float("grip") > 0.5
	if not held:
		menu_drag_side = ""
		return
	var delta := active_controller.global_transform * menu_drag_ctrl_start.inverse()
	menu_world_anchor.global_transform = delta * menu_drag_anchor_start_tf


# The XR pose is identity until tracking starts, so the initial world anchor
# would drop the menu on the floor. Once the head pose is valid, put the menu
# at eye level in front of the viewer. A manual drag cancels the one-time
# placement so the viewer never gets yanked mid-gesture.
func _menu_eye_anchor() -> void:
	if not menu_eye_anchor_pending:
		return
	if menu_drag_side != "":
		menu_eye_anchor_pending = false
		return
	if camera.global_position.y < 0.5:
		return
	if menu_world_anchor != null:
		menu_world_anchor.global_transform = camera.global_transform \
			* Transform3D(Basis.IDENTITY, menu_anchor)
	menu_eye_anchor_pending = false


# While attached, the menu anchor rides above the left wrist and keeps facing
# the viewer, so the panel works as a wrist display you can glance at.
func _update_menu_wrist_anchor() -> void:
	if menu_detached or menu_world_anchor == null or left_controller == null:
		return
	var xf := left_controller.global_transform
	var pos := xf.origin + xf.basis * WRIST_MENU_OFFSET
	menu_world_anchor.global_position = pos
	var to_cam := camera.global_position - pos
	if to_cam.length_squared() < 0.0001:
		return
	var z_axis := to_cam.normalized()
	var x_axis := Vector3.UP.cross(z_axis)
	if x_axis.length_squared() < 0.0001:
		return
	x_axis = x_axis.normalized()
	var y_axis := z_axis.cross(x_axis)
	menu_world_anchor.basis = Basis(x_axis, y_axis, z_axis)


# ---- Per-car quick panel + spline leader ------------------------------------

const CAR_PANEL_W := 0.42
const CAR_PANEL_H := 0.10
const CAR_DETAIL_W := 0.76
const CAR_DETAIL_H := 0.46
const CAR_PANEL_LIFT_MIN := 0.7
const CAR_PANEL_FRAME_T := 0.008

# Name plate floating over a car: just the model name on a dark board. Tapping
# it selects the car; the selected one wears a blue outline.
func _build_car_panel(slot: Dictionary) -> void:
	var panel := Node3D.new()
	panel.name = "CarPanel"
	panel.set_meta("car_slot", slot)
	cars_container.add_child(panel)
	slot["panel"] = panel
	var colliders: Array = []
	slot["panel_colliders"] = colliders

	var bg := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(CAR_PANEL_W, CAR_PANEL_H)
	bg.mesh = quad
	slot["panel_bg"] = quad
	bg.material_override = _make_ui_material(Color(0.05, 0.06, 0.08, 0.9), true)
	bg.position = Vector3(0, 0, -0.02)
	panel.add_child(bg)

	var bg_body := StaticBody3D.new()
	bg_body.name = "QBG"
	bg_body.collision_layer = 1
	bg_body.collision_mask = 0
	var bg_shape := BoxShape3D.new()
	bg_shape.size = Vector3(CAR_PANEL_W, CAR_PANEL_H, 0.012)
	slot["panel_bg_shape"] = bg_shape
	var bg_col := CollisionShape3D.new()
	bg_col.shape = bg_shape
	bg_body.add_child(bg_col)
	bg_body.position = Vector3(0, 0, -0.02)
	panel.add_child(bg_body)
	colliders.append(bg_body)

	var short_name := str((cars[int(slot["index"])] as Dictionary).get("short", "Car"))
	slot["panel_label"] = _make_ui_label(panel, short_name, 28, Vector3(0.0, 0.0, 0.006), 0.0012, Color(1, 1, 1, 0.95))
	var detail_label := _make_ui_label(panel, "", 22, Vector3(0.0, -0.055, 0.006), 0.0009, Color(0.92, 0.95, 1.0, 0.95))
	detail_label.visible = false
	slot["panel_detail_label"] = detail_label
	var accent_mesh := MeshInstance3D.new()
	var accent_quad := QuadMesh.new()
	accent_quad.size = Vector2(CAR_DETAIL_W - 0.10, 0.012)
	accent_mesh.mesh = accent_quad
	var accent_mat := _make_ui_material(Color(0.72, 0.04, 0.04), false)
	accent_mesh.material_override = accent_mat
	accent_mesh.position = Vector3(0.0, CAR_DETAIL_H * 0.5 - 0.030, 0.006)
	accent_mesh.visible = false
	panel.add_child(accent_mesh)
	slot["panel_accent"] = accent_mesh
	slot["panel_accent_mat"] = accent_mat

	# Four thin bars form the outline; hidden until the car is selected.
	var frame := Node3D.new()
	frame.name = "PanelFrame"
	var frame_mat := _make_ui_material(Color(0.30, 0.72, 1.0, 1.0), false)
	var t := CAR_PANEL_FRAME_T
	var bars: Array = [
		{"size": Vector3(CAR_PANEL_W + 2.0 * t, t, 0.006), "pos": Vector3(0.0, CAR_PANEL_H * 0.5 + t * 0.5, -0.012)},
		{"size": Vector3(CAR_PANEL_W + 2.0 * t, t, 0.006), "pos": Vector3(0.0, -CAR_PANEL_H * 0.5 - t * 0.5, -0.012)},
		{"size": Vector3(t, CAR_PANEL_H + 2.0 * t, 0.006), "pos": Vector3(-CAR_PANEL_W * 0.5 - t * 0.5, 0.0, -0.012)},
		{"size": Vector3(t, CAR_PANEL_H + 2.0 * t, 0.006), "pos": Vector3(CAR_PANEL_W * 0.5 + t * 0.5, 0.0, -0.012)},
	]
	var frame_bars: Array = []
	for b in bars:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = b["size"]
		bar.mesh = box
		bar.material_override = frame_mat
		bar.position = b["pos"]
		frame.add_child(bar)
		frame_bars.append(bar)
	panel.add_child(frame)
	slot["panel_frame"] = frame
	slot["panel_frame_bars"] = frame_bars
	frame.visible = false

	var leader := MeshInstance3D.new()
	leader.name = "CarLeader"
	var leader_mat := _make_ui_material(Color(0.45, 0.8, 1.0, 0.9), true)
	leader_mat.no_depth_test = true
	leader_mat.render_priority = 12
	leader.material_override = leader_mat
	cars_container.add_child(leader)
	slot["leader"] = leader

	# Ride point in car-local space: above the roof centre at a comfortable
	# lift. Dragging a plate only changes this offset, never a world lock.
	var lift := maxf(CAR_PANEL_LIFT_MIN, float(slot["roof_y"]) * 0.5 + 0.4)
	slot["panel_local"] = Vector3(0.0, float(slot["roof_y"]) + lift, 0.0)
	var slot_root: Node3D = slot["root"]
	if slot_root != null:
		panel.global_position = slot_root.global_transform * (slot["panel_local"] as Vector3)

	panel.visible = false
	leader.visible = false
	_style_menu_root(panel)
	slot["panel_mode"] = -1
	_apply_car_plate_style(slot)


func _apply_car_plate_style(slot: Dictionary) -> void:
	var panel: Node3D = slot.get("panel")
	if panel == null:
		return
	var mode: int = car_plate_mode
	var w := CAR_DETAIL_W if mode == 1 else CAR_PANEL_W
	var h := CAR_DETAIL_H if mode == 1 else CAR_PANEL_H
	slot["panel_size"] = Vector2(w, h)
	var bg: QuadMesh = slot.get("panel_bg") as QuadMesh
	if bg != null:
		bg.size = Vector2(w, h)
	var bg_shape: BoxShape3D = slot.get("panel_bg_shape") as BoxShape3D
	if bg_shape != null:
		bg_shape.size = Vector3(w, h, 0.012)
	var label: Label3D = slot.get("panel_label") as Label3D
	var detail: Label3D = slot.get("panel_detail_label") as Label3D
	var accent: MeshInstance3D = slot.get("panel_accent") as MeshInstance3D
	var entry: Dictionary = cars[clampi(int(slot["index"]), 0, cars.size() - 1)]
	if mode == 1:
		if label != null:
			label.text = str(entry.get("name", "Car"))
			label.font_size = 44
			label.pixel_size = 0.0010
			label.position = Vector3(0.0, h * 0.5 - 0.060, 0.006)
		if detail != null:
			detail.visible = true
			detail.font_size = 36
			detail.pixel_size = 0.0010
			detail.position = Vector3(0.0, -0.055, 0.006)
		if accent != null:
			accent.visible = true
			accent.position = Vector3(0.0, h * 0.5 - 0.030, 0.006)
			var aq := accent.mesh as QuadMesh
			if aq != null:
				aq.size = Vector2(maxf(w - 0.10, 0.2), 0.012)
	else:
		if label != null:
			label.text = str(entry.get("short", "Car"))
			label.font_size = 28
			label.pixel_size = 0.0012
			label.position = Vector3(0.0, 0.0, 0.006)
		if detail != null:
			detail.visible = false
			detail.font_size = 22
			detail.pixel_size = 0.0009
		if accent != null:
			accent.visible = false
	var t := CAR_PANEL_FRAME_T
	var frame_bars: Array = slot.get("panel_frame_bars", [])
	if frame_bars.size() >= 4:
		var sizes: Array = [
			Vector3(w + 2.0 * t, t, 0.006),
			Vector3(w + 2.0 * t, t, 0.006),
			Vector3(t, h + 2.0 * t, 0.006),
			Vector3(t, h + 2.0 * t, 0.006),
		]
		var positions: Array = [
			Vector3(0.0, h * 0.5 + t * 0.5, -0.012),
			Vector3(0.0, -h * 0.5 - t * 0.5, -0.012),
			Vector3(-w * 0.5 - t * 0.5, 0.0, -0.012),
			Vector3(w * 0.5 + t * 0.5, 0.0, -0.012),
		]
		for i in range(4):
			var bar: MeshInstance3D = frame_bars[i] as MeshInstance3D
			if bar == null:
				continue
			var box := bar.mesh as BoxMesh
			if box != null:
				box.size = sizes[i] as Vector3
			bar.position = positions[i] as Vector3
	slot["panel_mode"] = mode
	slot["panel_detail_cache"] = ""
	_refresh_car_plate_text(slot)


func _refresh_car_plate_text(slot: Dictionary) -> void:
	if car_plate_mode != 1:
		return
	var detail: Label3D = slot.get("panel_detail_label") as Label3D
	if detail == null:
		return
	var text := _car_plate_detail_text(slot)
	if str(slot.get("panel_detail_cache", "")) != text:
		detail.text = text
		slot["panel_detail_cache"] = text
	var accent_mat: StandardMaterial3D = slot.get("panel_accent_mat") as StandardMaterial3D
	if accent_mat != null:
		accent_mat.albedo_color = _slot_color_from_state(slot["state"] as Dictionary)


func _car_plate_detail_text(slot: Dictionary) -> String:
	var idx := clampi(int(slot["index"]), 0, cars.size() - 1)
	var entry: Dictionary = cars[idx]
	var st: Dictionary = slot["state"] as Dictionary
	var lines := PackedStringArray()
	lines.append("Длина: %s м" % _ru_num(float(entry.get("length", slot["length"]))))
	var width_fallback := float(slot.get("model_width", 2.0)) * float(slot.get("fit_scale", 1.0))
	var height_fallback := float(slot.get("roof_y", 0.0))
	lines.append("Ширина: %s м · Высота: %s м" % [
		_ru_num(float(entry.get("width", width_fallback))),
		_ru_num(float(entry.get("height", height_fallback)))
	])
	var wheelbase := float(entry.get("wheelbase", 0.0))
	if wheelbase > 0.0:
		lines.append("Колёсная база: %s м" % _ru_num(wheelbase))
	var scale_i := clampi(int(st.get("scale_index", 0)), 0, scale_labels.size() - 1)
	lines.append("Масштаб: %s" % str(scale_labels[scale_i]))
	if bool(slot.get("paint_found", false)):
		var c := _slot_color_from_state(st)
		lines.append("Цвет: %s · #%s" % [_slot_color_name_from_state(st), c.to_html(false).to_upper()])
		var finish_i := clampi(int(st.get("finish_index", 0)), 0, finish_labels.size() - 1)
		lines.append("Покрытие: %s" % str(finish_labels[finish_i]))
	else:
		lines.append("Цвет: ливрея (фиксированная)")
		lines.append("Покрытие: ливрея")
	return "\n".join(lines)


func _slot_color_from_state(st: Dictionary) -> Color:
	var sat_i := clampi(int(st.get("saturation_index", saturation_levels.size() - 1)), 0, saturation_levels.size() - 1)
	var sat_mult := float(saturation_levels[sat_i])
	if bool(st.get("custom_color_enabled", false)):
		return Color.from_hsv(
			fposmod(float(st.get("custom_hue", 0.965)), 1.0),
			clampf(float(st.get("custom_sat", 0.9)) * sat_mult, 0.0, 1.0),
			clampf(float(st.get("custom_value", 0.34)), 0.0, 1.0)
		)
	var ci := clampi(int(st.get("color_index", 0)), 0, colors.size() - 1)
	var base: Color = colors[ci]
	return Color.from_hsv(base.h, clampf(base.s * sat_mult, 0.0, 1.0), base.v)


func _slot_color_name_from_state(st: Dictionary) -> String:
	if bool(st.get("custom_color_enabled", false)):
		return str(st.get("paint_color_name", "Пресет"))
	var ci := clampi(int(st.get("color_index", 0)), 0, color_labels.size() - 1)
	return str(color_labels[ci]) if ci >= 0 and ci < color_labels.size() else "Пресет"


func _roof_world(slot: Dictionary) -> Vector3:
	var root: Node3D = slot["root"]
	if root == null:
		return Vector3.ZERO
	# The model is centred on X/Z with its bottom at Y=0 in root space, so the
	# roof centre sits straight up at the scaled model height.
	return root.global_transform * Vector3(0.0, float(slot["roof_y"]), 0.0)


func _update_car_panels() -> void:
	# Panels stay hidden while calibration or driving is active. While the menu
	# is open they remain visible for the «Данные» button, but lose their
	# collider so the menu pointer cannot hit them.
	var show := not calibration_mode and not drive_mode and car_plate_mode != 2
	for slot in car_slots:
		var panel: Node3D = slot.get("panel")
		if panel == null:
			continue
		if int(slot.get("panel_mode", -1)) != car_plate_mode:
			_apply_car_plate_style(slot)
		if car_plate_mode == 1:
			_refresh_car_plate_text(slot)
		var root: Node3D = slot.get("root")
		var visible_now := show and root != null and root.visible
		panel.visible = visible_now
		var leader: MeshInstance3D = slot.get("leader")
		if leader != null:
			leader.visible = visible_now
		var layer := 1 if (visible_now and not menu_open) else 0
		for c in (slot.get("panel_colliders", []) as Array):
			if c is StaticBody3D:
				(c as StaticBody3D).collision_layer = layer
		if not visible_now:
			continue
		# The plate rides its car: world position comes from the car transform
		# plus the user-dragged offset, unless this plate is being dragged now.
		var dragging: bool = panel_drag_side != "" and panel_drag_slot == slot
		if not dragging:
			panel.global_position = root.global_transform * (slot["panel_local"] as Vector3)
		var to_cam := camera.global_position - panel.global_position
		to_cam.y = 0.0
		if to_cam.length_squared() > 0.0001:
			panel.rotation.y = atan2(to_cam.x, to_cam.z)
		# Keep the detailed plate readable at any distance: its apparent width
		# stays about 22 degrees instead of shrinking to nothing above a 1:1 car.
		var panel_scale := 1.0
		if car_plate_mode == 1:
			var distance := camera.global_position.distance_to(panel.global_position)
			panel_scale = clampf(distance * 0.505, 0.25, 4.5)
		panel.scale = Vector3.ONE * panel_scale
		_update_leader_line(slot)


func _update_leader_line(slot: Dictionary) -> void:
	var leader: MeshInstance3D = slot.get("leader")
	if leader == null:
		return
	var panel: Node3D = slot["panel"]
	var panel_size: Vector2 = slot.get("panel_size", Vector2(CAR_PANEL_W, CAR_PANEL_H))
	var start := panel.global_transform * Vector3(0, -panel_size.y * 0.5, 0)
	var end := _roof_world(slot)
	var last_start: Vector3 = slot.get("leader_last_start", Vector3.ZERO)
	var last_end: Vector3 = slot.get("leader_last_end", Vector3.ZERO)
	if leader.mesh != null and start.distance_to(last_start) < 0.003 and end.distance_to(last_end) < 0.003:
		return
	slot["leader_last_start"] = start
	slot["leader_last_end"] = end
	var axis := end - start
	var perp := axis.cross(Vector3.UP)
	if perp.length_squared() < 0.0001:
		perp = Vector3.RIGHT
	perp = perp.normalized()
	var ctrl := (start + end) * 0.5 + perp * 0.08
	leader.mesh = _build_tube_mesh(start, ctrl, end, 0.0045)


func _bezier_point(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return p0 * inv * inv + p1 * 2.0 * inv * t + p2 * t * t


func _build_tube_mesh(p0: Vector3, p1: Vector3, p2: Vector3, radius: float) -> ArrayMesh:
	var segments := 12
	var radial := 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_ring: Array = []
	for i in range(segments + 1):
		var t := float(i) / float(segments)
		var p := _bezier_point(p0, p1, p2, t)
		var tangent := _bezier_point(p0, p1, p2, clampf(t + 0.02, 0.0, 1.0)) \
			- _bezier_point(p0, p1, p2, clampf(t - 0.02, 0.0, 1.0))
		if tangent.length_squared() < 0.000001:
			tangent = p2 - p0
		tangent = tangent.normalized()
		var ref := Vector3.UP if absf(tangent.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		var side := tangent.cross(ref).normalized()
		var up_axis := side.cross(tangent).normalized()
		var ring: Array = []
		for r in range(radial):
			var a := TAU * float(r) / float(radial)
			ring.append(p + (side * cos(a) + up_axis * sin(a)) * radius)
		if i > 0:
			for r in range(radial):
				var r2 := (r + 1) % radial
				st.add_vertex(prev_ring[r])
				st.add_vertex(ring[r])
				st.add_vertex(ring[r2])
				st.add_vertex(prev_ring[r])
				st.add_vertex(ring[r2])
				st.add_vertex(prev_ring[r2])
		prev_ring = ring
	st.generate_normals()
	return st.commit()


func _panel_slot_for_collider(collider: Object) -> Dictionary:
	var node := collider as Node
	while node != null:
		if node.has_meta("car_slot"):
			return node.get_meta("car_slot")
		node = node.get_parent()
	return {}


func _find_slot_for_collider(collider: Object) -> Dictionary:
	var node := collider as Node
	while node != null:
		for slot in car_slots:
			if slot.get("root") == node:
				return slot
		node = node.get_parent()
	return {}


# Only the selected car's name plate wears the blue outline.
func _update_panel_selection() -> void:
	for slot in car_slots:
		var frame: Node3D = slot.get("panel_frame")
		if frame != null:
			frame.visible = slot == selected_slot


func _update_car_panel_drag() -> void:
	if calibration_mode or drive_mode or menu_open:
		panel_drag_side = ""
		return
	if panel_drag_side == "":
		for side in ["left", "right"]:
			var controller: XRController3D = left_controller if side == "left" else right_controller
			var ray: RayCast3D = left_ray if side == "left" else right_ray
			if controller == null or ray == null or not ray.is_colliding():
				continue
			if controller.get_float("grip") <= 0.5:
				continue
			var slot := _panel_slot_for_collider(ray.get_collider())
			if slot.is_empty():
				continue
			var bg := ray.get_collider()
			if bg == null or str(bg.name) != "QBG":
				continue
			# A fresh tap selects the plate; only a moved hold drags it.
			if grip_press_pos.has(side) \
					and controller.global_position.distance_to(grip_press_pos[side]) < 0.04:
				continue
			var panel: Node3D = slot.get("panel")
			if panel == null:
				continue
			panel_drag_side = side
			panel_drag_slot = slot
			panel_drag_ctrl_start = controller.global_transform
			panel_drag_panel_start_tf = panel.global_transform
			break
	if panel_drag_side == "":
		return
	var active: XRController3D = left_controller if panel_drag_side == "left" else right_controller
	var held := active != null and active.get_float("grip") > 0.5
	if not held:
		panel_drag_side = ""
		panel_drag_slot = {}
		return
	var panel2: Node3D = panel_drag_slot.get("panel")
	if panel2 == null:
		panel_drag_side = ""
		return
	var delta := active.global_transform * panel_drag_ctrl_start.inverse()
	panel2.global_transform = delta * panel_drag_panel_start_tf
	# Store the dragged spot as a car-local offset so the plate keeps riding
	# the car after the drag ends.
	var drag_root: Node3D = panel_drag_slot.get("root")
	if drag_root != null:
		panel_drag_slot["panel_local"] = drag_root.global_transform.affine_inverse() * panel2.global_position


# With several cars — or nothing bound — the whole row is rebuilt in front of
# the viewer; a lone bound car simply steps back in front again.
func _place_pending_cars() -> void:
	if car_slots.size() > 1 or selected_slot.is_empty():
		_reset_all_cars()
	else:
		_place_car_in_front()


func _open_garage() -> void:
	menu_mode = "garage"
	_apply_menu_view()


func _garage_back() -> void:
	menu_mode = "main"
	_apply_menu_view()


func _layout_action_buttons() -> void:
	var gap := 0.012
	var total := 0.0
	var visible_count := 0
	for a in action_buttons:
		var b: StaticBody3D = a["button"]
		if b.visible:
			total += float(a["width"])
			visible_count += 1
	if visible_count == 0:
		return
	total += gap * float(visible_count - 1)
	var x := -total * 0.5
	for a in action_buttons:
		var b: StaticBody3D = a["button"]
		if not b.visible:
			continue
		var w := float(a["width"])
		b.position.x = x + w * 0.5
		b.position.y = -0.145
		x += w + gap


func _apply_menu_view() -> void:
	var active := menu_open and not calibration_mode
	var show_main := active and menu_mode == "main"
	var show_paint := active and menu_mode == "paint"
	var show_body := active and menu_mode == "body"
	var show_feat := active and menu_mode == "features"
	if palette_root != null:
		palette_root.visible = show_main
	_set_button_layer(menu_buttons, 1 if show_main else 0)
	_update_active_car_row()
	if body_action_button != null and door_nodes.is_empty() and hood_nodes.is_empty() and trunk_nodes.is_empty():
		body_action_button.collision_layer = 0
	if paint_root != null:
		paint_root.visible = show_paint
		_set_button_layer(paint_buttons, 1 if show_paint else 0)
	if body_root != null:
		body_root.visible = show_body
		_set_button_layer(body_buttons, 1 if show_body else 0)
	if feat_root != null:
		feat_root.visible = show_feat
		_set_button_layer(feat_buttons, 1 if show_feat else 0)
	if tuning_root != null:
		tuning_root.visible = active and menu_mode == "tuning"
	var show_garage := active and menu_mode == "garage"
	if spawn_root != null:
		spawn_root.visible = show_garage
		_set_button_layer(spawn_buttons, 1 if show_garage else 0)
	_refresh_tuning_ui()
	_update_hint()


func _close_menu() -> void:
	menu_forced = false
	_set_menu_open(false)


func _open_paint() -> void:
	menu_mode = "paint"
	_refresh_paint_ui()
	_apply_menu_view()


func _paint_back() -> void:
	menu_mode = "main"
	_apply_menu_view()


func _open_features() -> void:
	menu_mode = "features"
	_apply_menu_view()


func _features_back() -> void:
	menu_mode = "main"
	_apply_menu_view()


func _open_body() -> void:
	menu_mode = "body"
	_update_body_ui()
	_apply_menu_view()


func _body_back() -> void:
	menu_mode = "main"
	_apply_menu_view()


func _refresh_paint_ui() -> void:
	if paint_root == null:
		return
	var c := _current_paint_color()
	if paint_color_preview_mat != null:
		paint_color_preview_mat.albedo_color = c
	if paint_name_label != null:
		paint_name_label.text = "%s · %s" % [paint_color_name, "#" + c.to_html(false).to_upper()]
	if paint_finish_highlight != null and finish_index >= 0 and finish_index < paint_finish_buttons.size():
		var p: Vector3 = paint_finish_buttons[finish_index].position
		paint_finish_highlight.position = Vector3(p.x, p.y, -0.005)
	if paint_wheel_marker != null:
		paint_wheel_marker.visible = custom_color_enabled
		if custom_color_enabled:
			var sat_eff := clampf(custom_sat * float(saturation_levels[saturation_index]), 0.0, 1.0)
			var ang := custom_hue * TAU
			var rad := paint_wheel_radius * sat_eff
			paint_wheel_marker.position = Vector3(cos(ang) * rad, sin(ang) * rad, 0.016)
	if paint_value_marker != null:
		paint_value_marker.visible = custom_color_enabled
		if custom_color_enabled:
			var tv := clampf((custom_value - 0.05) / 0.95, 0.0, 1.0)
			paint_value_marker.position = Vector3(
				paint_value_center.x - paint_value_width * 0.5 + tv * paint_value_width,
				paint_value_center.y,
				0.016
			)
	_update_value_gradient()


func _update_value_gradient() -> void:
	if paint_value_mat == null:
		return
	var h := custom_hue
	var s := clampf(custom_sat * float(saturation_levels[saturation_index]), 0.0, 1.0)
	if not custom_color_enabled:
		var base: Color = colors[color_index]
		h = base.h
		s = clampf(base.s * float(saturation_levels[saturation_index]), 0.0, 1.0)
	paint_value_mat.set_shader_parameter("hue", h)
	paint_value_mat.set_shader_parameter("sat", s)


func _open_tuning() -> void:
	menu_mode = "tuning"
	_apply_menu_view()


func _tuning_back() -> void:
	menu_mode = "main"
	_apply_menu_view()


func _tune_group(delta: int) -> void:
	if tuning_groups.is_empty():
		return
	tuning_group_index = posmod(tuning_group_index + delta, tuning_groups.size())
	_refresh_tuning_ui()
	_update_hint()


func _set_tuning_option(index: int) -> void:
	if tuning_groups.is_empty():
		return
	var gi := clampi(tuning_group_index, 0, tuning_groups.size() - 1)
	var parts: Array = tuning_groups[gi].get("parts", [])
	var selection := index - 1
	if selection >= parts.size():
		return
	tuning_selection[gi] = selection
	_apply_tuning()
	_refresh_tuning_ui()
	_update_hint()


func _apply_tuning() -> void:
	if tuning_groups.is_empty():
		return
	for n in tuning_base_parts.keys():
		var base_node: Node3D = tuning_base_parts[n]
		base_node.visible = true
	for n in tuning_mod_parts.keys():
		var mod_node: Node3D = tuning_mod_parts[n]
		mod_node.visible = false
	for i in range(tuning_groups.size()):
		if i >= tuning_selection.size():
			continue
		var selection := int(tuning_selection[i])
		if selection < 0:
			continue
		var parts: Array = tuning_groups[i].get("parts", [])
		if selection >= parts.size():
			continue
		var part: Dictionary = parts[selection]
		for hide_name in part.get("hide", []):
			if tuning_base_parts.has(hide_name):
				var base_node: Node3D = tuning_base_parts[hide_name]
				base_node.visible = false
		var node_name := str(part.get("node", ""))
		if tuning_mod_parts.has(node_name):
			var mod_node: Node3D = tuning_mod_parts[node_name]
			mod_node.visible = true


func _refresh_tuning_ui() -> void:
	if tuning_root == null:
		return
	var active := menu_open and menu_mode == "tuning" and not calibration_mode
	tuning_root.visible = active
	if not active:
		_set_button_layer(tuning_buttons, 0)
		if tune_highlight != null:
			tune_highlight.visible = false
		return
	if tuning_groups.is_empty():
		tuning_title.text = "Тюнинг недоступен"
		tune_prev_button.visible = false
		tune_next_button.visible = false
		tune_prev_button.collision_layer = 0
		tune_next_button.collision_layer = 0
		for i in range(tune_option_buttons.size()):
			tune_option_buttons[i].visible = false
			tune_option_buttons[i].collision_layer = 0
		tune_back_button.visible = true
		tune_back_button.collision_layer = 1
		if tune_highlight != null:
			tune_highlight.visible = false
		return

	tuning_group_index = clampi(tuning_group_index, 0, tuning_groups.size() - 1)
	tuning_title.text = "Тюнинг: " + str(tuning_groups[tuning_group_index].get("title", ""))
	for btn in [tune_prev_button, tune_next_button, tune_back_button]:
		btn.visible = true
		btn.collision_layer = 1

	var parts: Array = tuning_groups[tuning_group_index].get("parts", [])
	var count := 1 + parts.size()
	var btn_w := 0.12
	var gap := 0.012
	var total := float(count) * btn_w + float(count - 1) * gap
	var x0 := -total * 0.5 + btn_w * 0.5
	for i in range(tune_option_buttons.size()):
		var btn := tune_option_buttons[i]
		var label := tune_option_labels[i]
		if i < count:
			btn.visible = true
			btn.collision_layer = 1
			btn.position.x = x0 + float(i) * (btn_w + gap)
			if i == 0:
				label.text = "Сток"
			else:
				var part_label := str(parts[i - 1].get("label", ""))
				label.text = part_label.replace("Вариант ", "Вар. ")
		else:
			btn.visible = false
			btn.collision_layer = 0

	var selected := 0
	if tuning_group_index < tuning_selection.size():
		var sel := int(tuning_selection[tuning_group_index])
		if sel >= 0:
			selected = sel + 1
	if selected < count and tune_highlight != null:
		var p := tune_option_buttons[selected].position
		tune_highlight.position = Vector3(p.x, p.y, -0.005)
		tune_highlight.visible = true
	elif tune_highlight != null:
		tune_highlight.visible = false


func _on_focus_lost() -> void:
	if engine_player != null:
		engine_player.stop()


func _on_focus_gained() -> void:
	if drive_mode and engine_running and engine_player != null:
		engine_player.play()


func _toggle_drive() -> void:
	if drive_mode:
		_stop_drive()
	else:
		_start_drive()


func _start_drive() -> void:
	if calibration_mode or car_root == null or drive_mode or selected_slot.is_empty():
		return
	if physics_mode:
		# The showroom gravity simulation must not fight the race rigid body.
		_set_physics_mode(false)
	# Remember the showroom arrangement so leaving the race returns the car to
	# where it stood before, at its previous scale.
	race_saved_scale_index = scale_index
	race_saved_hand_scale = hand_scale
	race_saved_transform = car_root.global_transform
	_save_race_player_view()
	cockpit_view = true
	cockpit_camera_active = false
	race_hidden_slots.clear()
	for slot in car_slots:
		var other_root: Node3D = slot.get("root")
		if other_root != null and other_root != car_root:
			race_hidden_slots.append({"root": other_root, "visible": other_root.visible})
			other_root.visible = false
	# The race is always the RC model at 1:10, on the calibrated floor.
	scale_index = RACE_SCALE_INDEX
	hand_scale = 1.0
	if not selected_slot.is_empty():
		var st := selected_slot["state"] as Dictionary
		st["scale_index"] = scale_index
		st["hand_scale"] = hand_scale
	_apply_scale()
	_update_palette_highlight()
	drive_mode = true
	engine_running = true
	drive_speed = 0.0
	race_steer_current = 0.0
	race_visual_primed = false
	preview_race_elapsed = 0.0
	engine_rev = 0.16
	limiter_time = 0.0
	limiter_active = false
	launch_smoke_time = 1.2
	_update_tire_smoke(false)
	_clear_grabs()
	menu_forced = false
	_set_menu_open(false)
	_ensure_race_ground()
	if vr_room_enabled:
		_position_vr_room()
		_ensure_race_props()
	_place_race_car_start()
	_create_race_body()
	_ensure_cockpit_wheel()
	if desktop_preview and preview_hide_cockpit_wheel:
		_remove_cockpit_wheel()
	if desktop_preview and not preview_hide_body_material.is_empty():
		_preview_hide_body_material(preview_hide_body_material)
	_ensure_engine_audio()
	if engine_player != null:
		engine_player.global_position = car_root.global_position + Vector3.UP * 0.10
		engine_player.pitch_scale = ENGINE_PITCH_IDLE + engine_rev * ENGINE_PITCH_RANGE
		engine_player.volume_db = -19.0 + engine_rev * 10.0 + (RACE_COCKPIT_AUDIO_DB if cockpit_camera_active else 0.0)
		engine_player.play()
	_update_cockpit_camera(0.0)
	_update_start_button_label()
	_update_hint()


func _stop_drive(exit_vr: bool = true) -> void:
	var was_driving := drive_mode
	_restore_race_player_view()
	race_origin_saved = false
	cockpit_camera_active = false
	_remove_cockpit_wheel()
	drive_mode = false
	engine_running = false
	drive_speed = 0.0
	race_steer_current = 0.0
	race_visual_primed = false
	engine_rev = 0.0
	limiter_time = 0.0
	limiter_active = false
	launch_smoke_time = 0.0
	_update_tire_smoke(false)
	if engine_player != null:
		engine_player.stop()
	if was_driving:
		_remove_race_body()
		_remove_race_ground()
		_clear_race_props()
		if not selected_slot.is_empty() and car_root != null:
			var st := selected_slot["state"] as Dictionary
			st["scale_index"] = race_saved_scale_index
			st["hand_scale"] = race_saved_hand_scale
			scale_index = race_saved_scale_index
			hand_scale = race_saved_hand_scale
			_apply_scale()
			car_root.global_transform = race_saved_transform
			car_root.visible = true
		for entry in race_hidden_slots:
			var hidden_root: Node3D = entry.get("root")
			if hidden_root != null:
				hidden_root.visible = bool(entry.get("visible", true))
		race_hidden_slots.clear()
		_update_palette_highlight()
	if exit_vr:
		_set_vr_room(false)
	_update_start_button_label()
	_update_hint()


func _update_start_button_label() -> void:
	if start_stop_label != null:
		start_stop_label.text = "Стоп" if drive_mode else "Рейс"


func _orient_car_for_driving() -> void:
	if car_root == null:
		return
	var cam_xf := camera.global_transform
	var forward := -cam_xf.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return
	forward = forward.normalized()
	var pos := car_root.global_position
	# Make the car face away from the viewer, along the current view direction.
	# Keep the current height so a car left on a table stays on the table.
	var target := pos + forward
	car_root.look_at(target, Vector3.UP)


func _ensure_race_ground() -> void:
	if race_ground != null:
		return
	race_ground = StaticBody3D.new()
	race_ground.name = "RaceGround"
	race_ground.collision_layer = RACE_GROUND_LAYER
	race_ground.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 0.10, 40.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	race_ground.add_child(col)
	add_child(race_ground)
	var cam_pos := camera.global_position
	race_ground.global_position = Vector3(cam_pos.x, floor_y - 0.05, cam_pos.z)


func _remove_race_ground() -> void:
	if race_ground == null:
		return
	race_ground.collision_layer = 0
	race_ground.queue_free()
	race_ground = null


func _create_race_body() -> void:
	if car_root == null or car_index < 0 or car_index >= cars.size():
		return
	var entry: Dictionary = cars[car_index]
	var slot := selected_slot
	var length := maxf(float(entry.get("length", slot.get("length", 4.5))), 0.1) * RACE_SCALE
	var width := maxf(float(slot.get("model_width", 2.0)) * float(slot.get("fit_scale", 1.0)), 0.1) * RACE_SCALE
	var height := maxf(float(slot.get("roof_y", 1.4)), 0.1) * RACE_SCALE
	var wheelbase := maxf(float(entry.get("wheelbase", length / RACE_SCALE * 0.65)) * RACE_SCALE, 0.05)
	var wheel_radius := clampf(height * 0.20, 0.016, 0.05)
	var rest_length := clampf(wheel_radius * 0.65, 0.008, 0.03)
	# Force the spring to sag to 55% of its rest length under the car's weight:
	# gravity per wheel / sag. This keeps a 1.6 kg 1:10 car from bottoming out
	# (Godot's default 5.88 N/mm is tuned for much heavier vehicles).
	var suspension_stiffness := clampf(9.8 / (4.0 * rest_length * 0.45), 80.0, 3000.0)
	# Godot's default wheel damping (0.83) is far below critical damping for a
	# stiff 1:10 spring, which makes the car chatter at low speed. Damp around
	# 65-80% of critical so it settles instead of hopping.
	var critical_damping := 2.0 * sqrt(suspension_stiffness)
	# Visual root height above ground at the loaded ride height.
	var h_offset := wheel_radius + rest_length * 0.55
	race_visual_offset = h_offset
	var track_width := width * 0.86

	var body := VehicleBody3D.new()
	body.name = "RaceBody"
	body.mass = RACE_MASS
	body.collision_layer = RACE_LAYER
	body.collision_mask = RACE_GROUND_LAYER | RACE_CONE_LAYER
	body.continuous_cd = true
	body.can_sleep = false
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0.0, height * 0.30 - h_offset, 0.0)
	add_child(body)

	var shape := BoxShape3D.new()
	shape.size = Vector3(width * 0.78, height * 0.50, length * 0.86)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, height * 0.5 - h_offset, 0.0)
	body.add_child(col)

	race_wheels.clear()
	for axle in [["front", -1.0], ["rear", 1.0]]:
		var is_front := str(axle[0]) == "front"
		var z := float(axle[1]) * wheelbase * 0.5
		for side in [-1.0, 1.0]:
			var wheel := VehicleWheel3D.new()
			wheel.position = Vector3(side * track_width * 0.5, 0.0, z)
			wheel.wheel_radius = wheel_radius
			wheel.wheel_rest_length = rest_length
			wheel.suspension_travel = rest_length * 0.8
			wheel.suspension_stiffness = suspension_stiffness
			wheel.damping_compression = critical_damping * RACE_DAMPING_COMPRESSION
			wheel.damping_relaxation = critical_damping * RACE_DAMPING_RELAXATION
			wheel.wheel_friction_slip = RACE_GRIP_FRONT if is_front else RACE_GRIP_REAR
			wheel.wheel_roll_influence = 0.1
			wheel.use_as_steering = is_front
			wheel.use_as_traction = not is_front
			body.add_child(wheel)
			race_wheels.append(wheel)

	var basis := car_root.global_transform.basis.orthonormalized()
	var origin := car_root.global_position + basis * Vector3(0.0, h_offset, 0.0)
	body.global_transform = Transform3D(basis, origin)
	race_body = body


func _race_visual_transform(raw_xf: Transform3D) -> Transform3D:
	if not race_visual_primed:
		race_visual_from = raw_xf
		race_visual_to = raw_xf
		race_visual_primed = true
		return raw_xf
	if raw_xf != race_visual_to:
		race_visual_from = race_visual_to
		race_visual_to = raw_xf
	var fraction := Engine.get_physics_interpolation_fraction()
	return race_visual_from.interpolate_with(race_visual_to, clampf(fraction, 0.0, 1.0))


func _remove_race_body() -> void:
	if race_body != null:
		race_body.collision_layer = 0
		race_body.collision_mask = 0
		race_body.queue_free()
	race_body = null
	race_wheels.clear()


func _race_car_entry() -> Dictionary:
	if car_index >= 0 and car_index < cars.size():
		return cars[car_index] as Dictionary
	return {}


func _cockpit_eye_local() -> Vector3:
	var entry := _race_car_entry()
	return entry.get("cockpit_eye", Vector3(-0.34, 1.05, 0.15)) as Vector3


func _build_round_cockpit_wheel(pivot: Node3D, radius: float) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.036, 0.042)
	dark.metallic = 0.55
	dark.roughness = 0.42
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.20, 0.21, 0.23)
	metal.metallic = 0.8
	metal.roughness = 0.28
	var marker_mat := StandardMaterial3D.new()
	marker_mat.albedo_color = Color(0.62, 0.06, 0.04)
	marker_mat.metallic = 0.2
	marker_mat.roughness = 0.4
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = maxf(radius - 0.055, 0.01)
	rim_mesh.outer_radius = radius
	rim_mesh.rings = 28
	rim_mesh.ring_segments = 12
	var rim := MeshInstance3D.new()
	rim.mesh = rim_mesh
	rim.material_override = dark
	rim.rotation.x = PI * 0.5
	pivot.add_child(rim)
	for angle in [0.0, PI, -PI * 0.5]:
		var spoke_root := Node3D.new()
		spoke_root.rotation.z = angle
		pivot.add_child(spoke_root)
		var spoke := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(radius * 0.95, 0.040, 0.020)
		spoke.mesh = box
		spoke.material_override = metal
		spoke.position = Vector3(radius * 0.48, 0.0, 0.0)
		spoke_root.add_child(spoke)
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.048
	hub_mesh.bottom_radius = 0.055
	hub_mesh.height = 0.060
	hub_mesh.radial_segments = 16
	var hub := MeshInstance3D.new()
	hub.mesh = hub_mesh
	hub.material_override = dark
	hub.rotation.x = PI * 0.5
	pivot.add_child(hub)
	var marker := MeshInstance3D.new()
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(0.024, 0.045, 0.025)
	marker.mesh = marker_mesh
	marker.material_override = marker_mat
	marker.position = Vector3(0.0, radius - 0.002, 0.0)
	pivot.add_child(marker)


func _build_f1_cockpit_wheel(pivot: Node3D, radius: float) -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.036, 0.042)
	dark.metallic = 0.55
	dark.roughness = 0.42
	var display_mat := StandardMaterial3D.new()
	display_mat.albedo_color = Color(0.02, 0.07, 0.16)
	display_mat.emission_enabled = true
	display_mat.emission = Color(0.05, 0.25, 0.45)
	display_mat.emission_energy_multiplier = 0.8
	var half_w := radius * 1.08
	var half_h := radius * 0.62
	var bars := [
		[Vector3(0.0, half_h, 0.0), Vector3(half_w * 2.0, 0.030, 0.045)],
		[Vector3(0.0, -half_h, 0.0), Vector3(half_w * 2.0, 0.030, 0.045)],
		[Vector3(-half_w, 0.0, 0.0), Vector3(0.040, half_h * 2.0, 0.045)],
		[Vector3(half_w, 0.0, 0.0), Vector3(0.040, half_h * 2.0, 0.045)],
	]
	for bar in bars:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = bar[1]
		mi.mesh = box
		mi.material_override = dark
		mi.position = bar[0]
		pivot.add_child(mi)
	var display := MeshInstance3D.new()
	var display_box := BoxMesh.new()
	display_box.size = Vector3(half_w * 0.55, half_h * 0.62, 0.050)
	display.mesh = display_box
	display.material_override = display_mat
	display.position = Vector3(0.0, 0.0, 0.005)
	pivot.add_child(display)


func _split_cockpit_mesh(mi: MeshInstance3D, center: Vector3, radius: float, hide_mat: Material) -> void:
	if mi == null or mi.mesh == null or not (mi.mesh is ArrayMesh):
		return
	var mesh := mi.mesh as ArrayMesh
	var to_car := car_root.global_transform.affine_inverse() * mi.global_transform
	var normal_basis := to_car.basis.orthonormalized()
	var region_r := radius * 1.35
	var half_depth := maxf(radius * 0.45, 0.05)
	var body_mesh := ArrayMesh.new()
	var wheel_mesh := ArrayMesh.new()
	var body_has := false
	var wheel_has := false
	for si in range(mesh.get_surface_count()):
		if mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(si)
		if arrays == null or arrays.is_empty():
			continue
		# Skinned surfaces are not present in these static car models; leave
		# them untouched rather than breaking their skinning.
		var bones = arrays[Mesh.ARRAY_BONES]
		if bones != null and bones.size() > 0:
			continue
		var raw_positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if raw_positions.is_empty():
			continue
		var indices: PackedInt32Array = PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		if indices.is_empty():
			for i in range(raw_positions.size()):
				indices.append(i)
		var car_positions := PackedVector3Array()
		car_positions.resize(raw_positions.size())
		for i in range(raw_positions.size()):
			car_positions[i] = to_car * raw_positions[i]
		var body_indices := PackedInt32Array()
		var wheel_indices := PackedInt32Array()
		for t in range(0, indices.size() - 2, 3):
			var p0 := car_positions[indices[t]]
			var p1 := car_positions[indices[t + 1]]
			var p2 := car_positions[indices[t + 2]]
			var all_inside := true
			for p in [p0, p1, p2]:
				if Vector2(p.x - center.x, p.y - center.y).length() > region_r:
					all_inside = false
					break
				if absf(p.z - center.z) > half_depth:
					all_inside = false
					break
			if all_inside:
				wheel_indices.append(indices[t])
				wheel_indices.append(indices[t + 1])
				wheel_indices.append(indices[t + 2])
			else:
				body_indices.append(indices[t])
				body_indices.append(indices[t + 1])
				body_indices.append(indices[t + 2])
		if wheel_indices.is_empty():
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mesh.surface_get_material(si)
		# Body copy: everything except the steering wheel triangles, in
		# car-root space so it can live directly under car_root.
		if not body_indices.is_empty():
			var body_arrays := _cockpit_arrays(arrays, body_indices)
			_transform_cockpit_arrays(body_arrays, to_car, normal_basis, Vector3.ZERO)
			body_arrays[Mesh.ARRAY_INDEX] = body_indices
			body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_arrays)
			body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, mat)
			body_has = true
		# Wheel copy: the actual model geometry, relative to the wheel pivot.
		var wheel_arrays := _cockpit_arrays(arrays, wheel_indices)
		_transform_cockpit_arrays(wheel_arrays, to_car, normal_basis, center)
		wheel_arrays[Mesh.ARRAY_INDEX] = wheel_indices
		wheel_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, wheel_arrays)
		wheel_mesh.surface_set_material(wheel_mesh.get_surface_count() - 1, mat)
		wheel_has = true
		cockpit_split_restores.append({
			"mi": mi,
			"surface": si,
			"override": mi.get_surface_override_material(si),
		})
		mi.set_surface_override_material(si, hide_mat)
	if body_has:
		var body_copy := MeshInstance3D.new()
		body_copy.name = "CockpitBodyCopy"
		body_copy.mesh = body_mesh
		car_root.add_child(body_copy)
		cockpit_split_nodes.append(body_copy)
	if wheel_has:
		var wheel_copy := MeshInstance3D.new()
		wheel_copy.name = "CockpitWheelGeometry"
		wheel_copy.mesh = wheel_mesh
		cockpit_wheel_pivot.add_child(wheel_copy)
		cockpit_split_nodes.append(wheel_copy)


func _cockpit_arrays(source: Array, subset: PackedInt32Array) -> Array:
	# Rebuild a clean standard surface. The glTF importer puts a non-standard
	# custom vertex channel on these meshes; carrying it into a fresh ArrayMesh
	# fails in Godot 4.7, so the cockpit copies use the standard channels only.
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	for idx in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if source[idx] != null:
			out[idx] = source[idx].duplicate()
	return out


func _transform_cockpit_arrays(arrays: Array, to_car: Transform3D, normal_basis: Basis, subtract_center: Vector3) -> void:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in range(positions.size()):
		positions[i] = to_car * positions[i] - subtract_center
	arrays[Mesh.ARRAY_VERTEX] = positions
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(normals.size()):
			normals[i] = (normal_basis * normals[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(tangents.size() / 4):
			var tangent := Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			tangent = (normal_basis * tangent).normalized()
			tangents[i * 4] = tangent.x
			tangents[i * 4 + 1] = tangent.y
			tangents[i * 4 + 2] = tangent.z
		arrays[Mesh.ARRAY_TANGENT] = tangents


func _ensure_cockpit_wheel() -> void:
	if cockpit_wheel_pivot != null or car_root == null:
		return
	var entry := _race_car_entry()
	var style := str(entry.get("cockpit_wheel_style", "round"))
	if style == "none":
		return
	var radius := float(entry.get("cockpit_wheel_radius", 0.18))
	if radius <= 0.001:
		return
	var wheel_pos: Vector3 = entry.get("cockpit_wheel", Vector3(-0.34, 0.73, -0.25))
	cockpit_wheel_pivot = Node3D.new()
	cockpit_wheel_pivot.name = "CockpitSteeringWheel"
	cockpit_wheel_pivot.position = wheel_pos
	car_root.add_child(cockpit_wheel_pivot)
	cockpit_split_restores.clear()
	cockpit_split_nodes.clear()
	var hide_mat := StandardMaterial3D.new()
	hide_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hide_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	hide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var nodes := car_model.find_children("*", "MeshInstance3D", true, false)
	if car_model is MeshInstance3D:
		nodes.append(car_model)
	for node in nodes:
		_split_cockpit_mesh(node as MeshInstance3D, wheel_pos, radius, hide_mat)


func _preview_hide_body_material(material_name: String) -> void:
	if material_name.is_empty() or car_model == null:
		return
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for node in car_model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name == material_name:
				mi.set_surface_override_material(i, tint)


func _remove_cockpit_wheel() -> void:
	for entry in cockpit_split_restores:
		var mi = entry.get("mi")
		if mi != null and is_instance_valid(mi):
			mi.set_surface_override_material(int(entry.get("surface", 0)), entry.get("override"))
	cockpit_split_restores.clear()
	for node in cockpit_split_nodes:
		if node != null and is_instance_valid(node):
			node.queue_free()
	cockpit_split_nodes.clear()
	if cockpit_wheel_pivot != null:
		cockpit_wheel_pivot.queue_free()
		cockpit_wheel_pivot = null


func _set_cockpit_wheel_visible(_shown: bool) -> void:
	if cockpit_wheel_pivot != null:
		cockpit_wheel_pivot.rotation.z = race_steer_current * 2.4


func _save_race_player_view() -> void:
	if race_camera_near < 0.0:
		race_camera_near = camera.near
	race_origin_transform = $XROrigin3D.global_transform
	race_saved_world_scale = $XROrigin3D.world_scale
	race_origin_saved = true


func _restore_race_player_view() -> void:
	if race_origin_saved:
		$XROrigin3D.global_transform = race_origin_transform
		$XROrigin3D.world_scale = race_saved_world_scale
		cockpit_camera_active = false
	if race_camera_near >= 0.0:
		camera.near = race_camera_near


func _update_cockpit_camera(_delta: float) -> void:
	if not drive_mode or race_body == null or car_root == null:
		return
	var want_cockpit := cockpit_view and not menu_open and not calibration_mode
	if not want_cockpit:
		_restore_race_player_view()
		_set_cockpit_wheel_visible(true)
		return
	if not cockpit_camera_active:
		cockpit_head_reference = camera.transform.basis
		cockpit_camera_active = true
	# Shrink the tracked player and IPD to the 1:10 car. Without this, two real
	# eyes 6 cm apart sit inside a 0.15 m cabin and stereo fusion breaks down.
	$XROrigin3D.world_scale = RACE_SCALE
	# Put the camera at the seat: car rotation, head rotation relative to the
	# pose at entry, with the physical head translation cancelled.
	var car_xf := car_root.global_transform
	var car_basis := car_xf.basis.orthonormalized()
	var origin_basis := car_basis * cockpit_head_reference.inverse()
	var eye_world := car_xf * _cockpit_eye_local()
	var head_local := camera.transform
	var origin := eye_world - origin_basis * head_local.origin
	$XROrigin3D.global_transform = Transform3D(origin_basis, origin)
	camera.near = 0.002
	_set_cockpit_wheel_visible(true)


func _ensure_engine_audio() -> void:
	if engine_player != null:
		return
	var stream := load(ENGINE_SAMPLE_PATH) as AudioStreamWAV
	if stream == null:
		push_error("Engine sample not found: " + ENGINE_SAMPLE_PATH)
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(round(stream.get_length() * float(stream.mix_rate)))
	engine_player = AudioStreamPlayer3D.new()
	engine_player.name = "RaceMotorAudio"
	engine_player.stream = stream
	engine_player.volume_db = -28.0
	engine_player.unit_size = 2.0
	engine_player.max_distance = 16.0
	engine_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	engine_player.panning_strength = 1.0
	engine_player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	add_child(engine_player)
	if audio_listener == null:
		audio_listener = AudioListener3D.new()
		audio_listener.name = "RaceAudioListener"
		camera.add_child(audio_listener)
		audio_listener.make_current()


func _update_drive(delta: float) -> void:
	if race_body == null:
		return
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var handbrake := 0.0
	if not menu_open and not calibration_mode:
		throttle = right_controller.get_float("trigger")
		brake = right_controller.get_float("grip")
		steer = right_controller.get_vector2("primary").x
		# Left grip is the handbrake so throttle/steer stay fully usable on the
		# right controller.
		handbrake = left_controller.get_float("grip")
	if desktop_preview and preview_drive_throttle >= 0.0:
		throttle = preview_drive_throttle
	if desktop_preview and (preview_drive_pulse > 0.0 or preview_drive_reverse_after > 0.0):
		preview_race_elapsed += delta
		if preview_drive_reverse_after > 0.0 and preview_race_elapsed > preview_drive_reverse_after:
			throttle = 0.0
			brake = 1.0
		elif preview_drive_pulse > 0.0 and preview_race_elapsed > preview_drive_pulse:
			throttle = 0.0
			brake = 0.0
	if desktop_preview and preview_drive_brake >= 0.0:
		brake = preview_drive_brake
	if desktop_preview and preview_drive_steer != 0.0:
		steer = preview_drive_steer
	if desktop_preview and preview_handbrake:
		handbrake = 1.0
	var handbrake_active := handbrake > 0.5 and not menu_open and not calibration_mode
	var controls_enabled := not menu_open and not calibration_mode
	var raw_body_xf := race_body.global_transform
	var forward := -raw_body_xf.basis.z
	drive_speed = race_body.linear_velocity.dot(forward)

	# COPY the physics body onto the visual car before wheels/smoke so the whole
	# model follows the rigid body. The body origin is raised by the suspension
	# offset; the visual root sits at the wheels' ground plane.
	# Keep the visual car on the latest physics transform. (Interpolating it
	# between 60 Hz physics ticks looked smoother in theory but stuttered worse
	# on the headset, so the direct copy is intentional.)
	var body_xf := raw_body_xf
	var visual_origin := body_xf.origin + body_xf.basis * Vector3(0.0, -race_visual_offset, 0.0)
	car_root.global_transform = Transform3D(
		body_xf.basis.scaled(Vector3.ONE * RACE_SCALE),
		visual_origin
	)

	var steer_target := -steer * RACE_STEER_ANGLE if controls_enabled else 0.0
	race_steer_current = move_toward(race_steer_current, steer_target, RACE_STEER_RATE * delta)
	race_body.steering = race_steer_current
	# Rear grip drops as the steering input grows (and further on the handbrake),
	# so a sharp turn carries the tail out a little instead of railing the car.
	var rear_grip := RACE_GRIP_REAR * lerpf(1.0, 0.55, clampf(absf(steer), 0.0, 1.0))
	if handbrake_active:
		rear_grip *= 0.80
	# A locked front tire with normal grip anchors the car and kills the donut.
	# Let the locked fronts slide while the rear axle drives.
	var front_grip := RACE_GRIP_FRONT * (0.18 if handbrake_active else 1.0)
	for wheel in race_wheels:
		wheel.engine_force = 0.0
		wheel.brake = 0.0
		wheel.wheel_friction_slip = front_grip if wheel.use_as_steering else rear_grip
	if controls_enabled:
		if handbrake_active:
			# Handbrake locks the FRONT pair; throttle still drives the rear
			# wheels. Holding handbrake + throttle + steering lets the car
			# pivot around the locked front axle like a donut/drift toy.
			for wheel in race_wheels:
				if wheel.use_as_steering:
					wheel.brake = RACE_HANDBRAKE_FORCE
			if throttle > 0.05:
				for wheel in race_wheels:
					if wheel.use_as_traction:
						wheel.engine_force = -RACE_ENGINE_FORCE * throttle * RACE_HANDBRAKE_ENGINE_MULT
		elif throttle > 0.05:
			for wheel in race_wheels:
				if wheel.use_as_traction:
					# VehicleBody3D's positive engine_force drives along its +Z;
					# the model faces -Z, so forward is negative engine force.
					wheel.engine_force = -RACE_ENGINE_FORCE * throttle
		elif brake > 0.05:
			# Lower trigger = brake that turns into reverse. Driving reverse
			# torque against forward motion gives the same smooth roll-through
			# as reverse -> forward. While still rolling forward use a stronger
			# reverse torque so it slows down about twice as quickly; the
			# reverse speed itself stays unchanged.
			var reverse_force := RACE_REVERSE_FORCE
			if drive_speed > 0.15:
				reverse_force *= RACE_FORWARD_REVERSE_BRAKE_MULT
			for wheel in race_wheels:
				if wheel.use_as_traction:
					wheel.engine_force = reverse_force * brake
	else:
		# Menu open: hold the car so it does not drive into a wall while the
		# player switches the VR room or the next setting.
		for wheel in race_wheels:
			wheel.brake = RACE_BRAKE_FORCE

	if controls_enabled and handbrake_active and throttle > 0.05:
		# Arcade donut assist: the front axle is locked, so push the rear and
		# add a steering-proportional yaw impulse. This is deliberately a little
		# toy-like (GTA) but makes handbrake + gas + steering rotate the car.
		race_body.apply_central_force(-raw_body_xf.basis.z * RACE_DONUT_FORCE * throttle)
		var turn := race_steer_current / RACE_STEER_ANGLE
		race_body.apply_torque(Vector3.UP * turn * RACE_DONUT_TORQUE * throttle)
	if preview_race_log and race_wheels.size() >= 4:
		print("WHEELS f0=", race_wheels[0].engine_force, "/", race_wheels[0].brake,
			" r0=", race_wheels[2].engine_force, "/", race_wheels[2].brake,
			" steer=", race_body.steering, " throttle=", throttle, " brake=", brake, " hb=", handbrake)

	if engine_running:
		var abs_ratio := clampf(abs(drive_speed) / RACE_MAX_SPEED_FOR_AUDIO, 0.0, 1.0)
		var target_rev := 0.16 + throttle * 0.52 + abs_ratio * 0.32
		if handbrake_active and throttle > 0.05:
			target_rev = 1.0
		target_rev = clampf(target_rev, 0.0, 1.0)
		var rev_rate := 3.2 if target_rev > engine_rev else 1.8
		engine_rev = move_toward(engine_rev, target_rev, rev_rate * delta)
		if target_rev >= 0.999 and engine_rev > 0.965:
			limiter_time += delta
			limiter_active = true
			# Rev limiter: rapid spark cut, felt as RPM/pitch flutter at the top.
			engine_rev = 0.955 + 0.045 * (0.5 + 0.5 * sin(TAU * 12.0 * limiter_time))
		else:
			limiter_time = 0.0
			limiter_active = false
		if engine_player != null:
			engine_player.global_position = car_root.global_position + Vector3.UP * 0.10
			var pitch := ENGINE_PITCH_IDLE + engine_rev * ENGINE_PITCH_RANGE
			var vol := -19.0 + engine_rev * 10.0 + throttle * 2.0 + (RACE_COCKPIT_AUDIO_DB if cockpit_camera_active else 0.0)
			if limiter_active:
				pitch += 0.030 * sin(TAU * 24.0 * limiter_time)
				vol -= 4.0 * (0.5 + 0.5 * sin(TAU * 16.0 * limiter_time))
			engine_player.pitch_scale = pitch
			engine_player.volume_db = vol

	# Visual wheel spin/steer on the model itself.
	var wheel_steer := race_steer_current
	var wheel_radius := maxf(0.07 * car_length * car_root.scale.x, 0.001)
	var wheel_spin := drive_speed * delta / wheel_radius if abs(drive_speed) > 0.001 else 0.0
	for wheel in wheel_nodes:
		var is_front := bool(wheel.get("front", false))
		var spin_delta := wheel_spin
		if handbrake_active and not is_front:
			spin_delta = 0.0
		var spin_now := float(wheel.get("spin", 0.0)) - spin_delta
		wheel["spin"] = spin_now
		var wnode: Node3D = wheel["node"]
		var steer_now := wheel_steer if is_front else 0.0
		wnode.rotation = Vector3(
			float(wheel.get("base_x", 0.0)) + spin_now,
			float(wheel.get("base_y", 0.0)) + steer_now,
			float(wheel.get("base_z", 0.0))
		)

	# Launch smoke is a short burst when drive first gets throttle; handbrake +
	# throttle is a continuous rear-tyre burnout.
	var burnout := handbrake_active and throttle > 0.05
	var launch_smoke := false
	if launch_smoke_time > 0.0 and throttle > 0.05 and not handbrake_active:
		launch_smoke = true
		launch_smoke_time = maxf(launch_smoke_time - delta, 0.0)
	_update_tire_smoke(launch_smoke or burnout, burnout)
	if preview_race_log and race_body != null:
		var lat_speed := race_body.linear_velocity.dot(body_xf.basis.x)
		var skid := 1.0
		for wheel in race_wheels:
			skid = minf(skid, wheel.get_skidinfo())
		print("RACE pos=", race_body.global_position, " rot_y=", race_body.rotation.y,
			" speed=", drive_speed, " lat=", lat_speed, " skid=", skid,
			" vy=", race_body.linear_velocity.y,
			" brake=", brake, " hb=", handbrake, " t=", preview_race_elapsed)
	if not menu_open:
		_update_hint()


func _ensure_tire_smoke() -> void:
	if not tire_smoke_nodes.is_empty():
		return
	var puff := _make_smoke_texture()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	mat.albedo_texture = puff
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.75, 0.75)
	quad.material = mat
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.10, 0.55, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.50),
		Color(1.0, 1.0, 1.0, 0.25),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	for i in range(2):
		var p := CPUParticles3D.new()
		p.name = "TireSmoke%d" % i
		p.amount = 36
		p.lifetime = 1.45
		p.one_shot = false
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.14
		p.direction = Vector3.UP
		p.spread = 55.0
		p.gravity = Vector3(0.0, 0.20, 0.0)
		p.initial_velocity_min = 0.15
		p.initial_velocity_max = 0.70
		p.damping_min = 0.20
		p.damping_max = 0.60
		p.scale_amount_min = 0.50
		p.scale_amount_max = 1.25
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -25.0
		p.angular_velocity_max = 25.0
		p.randomness = 0.60
		p.fixed_fps = 30
		p.mesh = quad
		p.color = Color(0.74, 0.74, 0.74, 1.0)
		p.color_ramp = ramp
		p.emitting = false
		add_child(p)
		tire_smoke_nodes.append(p)


func _make_smoke_texture() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 1337
	noise.frequency = 0.045
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	for y in range(size):
		for x in range(size):
			var dx := float(x) + 0.5 - float(size) * 0.5
			var dy := float(y) + 0.5 - float(size) * 0.5
			var d := Vector2(dx, dy).length() / (float(size) * 0.5)
			var mask := clampf(1.0 - d, 0.0, 1.0)
			mask = mask * mask * (3.0 - 2.0 * mask)
			var n := noise.get_noise_2d(float(x), float(y))
			var a := clampf(mask * (0.55 + 0.45 * n), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _update_tire_smoke(emit_smoke: bool, strong: bool = false) -> void:
	if emit_smoke:
		_ensure_tire_smoke()
	if tire_smoke_nodes.is_empty():
		return
	if car_root == null or wheel_nodes.is_empty():
		for p in tire_smoke_nodes:
			(p as CPUParticles3D).emitting = false
		return
	var rear: Array = []
	for wheel in wheel_nodes:
		if not bool(wheel.get("front", false)):
			rear.append(wheel["node"])
	if rear.is_empty():
		for p in tire_smoke_nodes:
			(p as CPUParticles3D).emitting = false
		return
	var model_scale := maxf(car_root.scale.x, 0.001)
	var wheel_radius := maxf(0.07 * car_length * model_scale, 0.001)
	var car_basis := car_root.global_transform.basis
	var rear_dir := car_basis.z.normalized()
	var side_dir := car_basis.x.normalized()
	var rear_offset := 0.12 * car_length * model_scale if strong else 0.0
	var side_offset := 0.025 * car_length * model_scale if strong else 0.0
	for i in range(tire_smoke_nodes.size()):
		var p: CPUParticles3D = tire_smoke_nodes[i]
		if i >= rear.size():
			p.emitting = false
			continue
		var wnode: Node3D = rear[i]
		var side_sign := 1.0 if (wnode.global_position - car_root.global_position).dot(side_dir) >= 0.0 else -1.0
		p.scale = Vector3.ONE * model_scale * (1.0 if strong else 0.85)
		p.global_position = wnode.global_position - Vector3.UP * wheel_radius * 0.93 \
			+ rear_dir * rear_offset + side_dir * side_sign * side_offset
		p.emitting = emit_smoke


func _set_button_layer(buttons: Array, layer: int) -> void:
	for b in buttons:
		if b is StaticBody3D:
			(b as StaticBody3D).collision_layer = layer


func _build_calibration_ui() -> void:
	calibration_root = Node3D.new()
	calibration_root.name = "FloorCalibration"
	calibration_root.position = Vector3(0.0, -0.30, -1.0)
	camera.add_child(calibration_root)

	var background := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.96, 0.10)
	background.mesh = quad
	background.material_override = _make_ui_material(Color(0.02, 0.025, 0.035, 0.72), true)
	background.position = Vector3(0.0, 0.0, -0.02)
	calibration_root.add_child(background)

	var defs: Array = [
		{"name": "CalibConfirm", "text": "Начать", "w": 0.24},
		{"name": "CalibFloor", "text": "Пол", "w": 0.14},
		{"name": "CalibTable", "text": "Стол", "w": 0.14},
		{"name": "CalibUp", "text": "Выше +5", "w": 0.17},
		{"name": "CalibDown", "text": "Ниже −5", "w": 0.17},
	]
	var gap := 0.012
	var total := 0.0
	for d in defs:
		total += float(d["w"])
	total += gap * float(defs.size() - 1)
	var x := -total * 0.5
	for d in defs:
		var w := float(d["w"])
		var button := _make_ui_button(str(d["name"]), Vector2(w, 0.05), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(x + w * 0.5, 0.0, 0.0)
		var label := Label3D.new()
		label.text = str(d["text"])
		label.font_size = 30
		label.pixel_size = 0.0009
		label.outline_size = 4
		label.modulate = Color(1, 1, 1, 1)
		label.position = Vector3(0.0, 0.0, 0.012)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_child(label)
		calibration_root.add_child(button)
		calibration_buttons.append(button)
		x += w + gap

	calibration_root.visible = false
	_set_button_layer(calibration_buttons, 0)
	_build_floor_grid()


func _build_floor_grid() -> void:
	var mesh := ImmediateMesh.new()
	var mat := _make_ui_material(Color(0.35, 0.82, 1.0, 0.85), true)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in range(-4, 5):
		var o := float(i) * 0.5
		mesh.surface_add_vertex(Vector3(-2.0, 0.0, o))
		mesh.surface_add_vertex(Vector3(2.0, 0.0, o))
		mesh.surface_add_vertex(Vector3(o, 0.0, -2.0))
		mesh.surface_add_vertex(Vector3(o, 0.0, 2.0))
	mesh.surface_end()
	floor_grid = MeshInstance3D.new()
	floor_grid.name = "FloorGrid"
	floor_grid.mesh = mesh
	floor_grid.position = Vector3(0.0, 0.003, 0.0)
	floor_grid.visible = false
	add_child(floor_grid)


func _build_tuning_ui() -> void:
	tuning_root = Node3D.new()
	tuning_root.name = "Tuning"
	tuning_root.position = Vector3(0.0, -0.40, -1.05)
	camera.add_child(tuning_root)

	var background := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.68, 0.36)
	background.mesh = quad
	background.material_override = _make_ui_material(Color(0.02, 0.025, 0.035, 0.80), true)
	background.position = Vector3(0.0, -0.02, -0.02)
	tuning_root.add_child(background)

	tuning_title = Label3D.new()
	tuning_title.text = "Тюнинг"
	tuning_title.font_size = 30
	tuning_title.pixel_size = 0.0009
	tuning_title.outline_size = 5
	tuning_title.modulate = Color(1, 1, 1, 1)
	tuning_title.position = Vector3(0.0, 0.13, 0.01)
	tuning_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tuning_root.add_child(tuning_title)

	tune_prev_button = _make_ui_button("TunePrev", Vector2(0.09, 0.05), Color(0.14, 0.16, 0.2, 1.0))
	tune_prev_button.position = Vector3(-0.25, 0.07, 0.0)
	_add_button_label(tune_prev_button, "<")
	tuning_root.add_child(tune_prev_button)
	tuning_buttons.append(tune_prev_button)

	tune_next_button = _make_ui_button("TuneNext", Vector2(0.09, 0.05), Color(0.14, 0.16, 0.2, 1.0))
	tune_next_button.position = Vector3(0.25, 0.07, 0.0)
	_add_button_label(tune_next_button, ">")
	tuning_root.add_child(tune_next_button)
	tuning_buttons.append(tune_next_button)

	for i in range(5):
		var button := _make_ui_button("TuneOpt_%d" % i, Vector2(0.12, 0.05), Color(0.14, 0.16, 0.2, 1.0))
		button.position = Vector3(0.0, -0.02, 0.0)
		var label := _add_button_label(button, "", 26)
		button.visible = false
		tuning_root.add_child(button)
		tune_option_buttons.append(button)
		tune_option_labels.append(label)
		tuning_buttons.append(button)

	tune_back_button = _make_ui_button("TuneBack", Vector2(0.18, 0.05), Color(0.14, 0.16, 0.2, 1.0))
	tune_back_button.position = Vector3(0.0, -0.12, 0.0)
	_add_button_label(tune_back_button, "Назад", 26)
	tuning_root.add_child(tune_back_button)
	tuning_buttons.append(tune_back_button)

	tune_highlight = MeshInstance3D.new()
	var hbox := BoxMesh.new()
	hbox.size = Vector3(0.132, 0.062, 0.002)
	tune_highlight.mesh = hbox
	tune_highlight.material_override = _make_ui_material(Color(1, 1, 1, 1), false)
	tune_highlight.position = Vector3(0.0, -0.02, -0.005)
	tune_highlight.visible = false
	tuning_root.add_child(tune_highlight)

	tuning_root.visible = false
	_set_button_layer(tuning_buttons, 0)


func _enter_calibration() -> void:
	if drive_mode:
		_stop_drive()
	calibration_mode = true
	menu_open = false
	menu_forced = false
	menu_mode = "main"
	# Keep the chosen height: re-opening calibration on a table starts at the table.
	place_pending = false
	for slot in car_slots:
		var slot_root: Node3D = slot.get("root")
		if slot_root != null:
			slot_root.visible = false
	_apply_menu_view()
	if calibration_root != null:
		calibration_root.visible = true
	_set_button_layer(calibration_buttons, 1)
	if floor_grid != null:
		floor_grid.visible = true
		floor_grid.position.y = floor_y + 0.003
	_update_hint()


func _confirm_floor() -> void:
	if not calibration_mode:
		return
	calibration_mode = false
	menu_open = false
	menu_mode = "main"
	if calibration_root != null:
		calibration_root.visible = false
	_set_button_layer(calibration_buttons, 0)
	if floor_grid != null:
		floor_grid.visible = false
	place_pending = true
	frames_since_load = 0
	for slot in car_slots:
		var slot_root: Node3D = slot.get("root")
		if slot_root != null:
			slot_root.visible = false
	_apply_menu_view()
	_update_hint()


func _set_floor_height(height: float, save_to_mode: bool = true) -> void:
	if not calibration_mode:
		return
	floor_y = clampf(height, FLOOR_MIN_Y, FLOOR_MAX_Y)
	if save_to_mode:
		if floor_mode == "table":
			table_saved_height = floor_y
		else:
			floor_saved_height = floor_y
	if floor_grid != null:
		floor_grid.position.y = floor_y + 0.003
	_update_hint()


func _select_floor_mode(mode: String) -> void:
	if not calibration_mode:
		return
	floor_mode = "table" if mode == "table" else "floor"
	_set_floor_height(table_saved_height if floor_mode == "table" else floor_saved_height, false)


func _nudge_floor(amount: float) -> void:
	_set_floor_height(floor_y + amount)


func _reset_floor_mode() -> void:
	_set_floor_height(TABLE_HEIGHT if floor_mode == "table" else 0.0)


func _make_empty_slot() -> Dictionary:
	var ha: Array[BaseMaterial3D] = []
	var ga: Array[BaseMaterial3D] = []
	var ca: Array[BaseMaterial3D] = []
	return {
		"root": null, "fit": null, "model": null, "index": -1,
		"length": 0.0, "model_width": 2.0, "fit_scale": 1.0,
		"base_offset": Vector3.ZERO, "roof_y": 1.4,
		"state": {},
		"paint_mat": null, "paint_found": false,
		"headlight_mats": ha, "glass_mats": ga, "glass_base": {},
		"chrome_mats": ca, "chrome_base": {},
		"interior_mats": [], "interior_orig": {},
		"doors": [], "hood": [], "trunk": [], "wheels": [],
		"tuning_groups": [], "tuning_selection": [], "tuning_group_index": 0,
		"tuning_base_parts": {}, "tuning_mod_parts": {}, "mods_root": null,
		"panel": null, "panel_frame": null, "panel_local": Vector3.ZERO,
		"panel_last_p0": Vector3.ZERO, "panel_last_p2": Vector3.ZERO,
		"leader": null, "shadow": null,
		"falling": false, "fall_vel_y": 0.0, "upright_basis": Basis.IDENTITY,
	}


func _default_slot_state() -> Dictionary:
	return {
		"color_index": 0, "finish_index": 0, "saturation_index": 4,
		"custom_color_enabled": false, "custom_hue": 0.965, "custom_sat": 0.9, "custom_value": 0.34,
		"paint_color_name": "Пресет",
		"tint_index": 0, "chrome_deleted": false, "headlights_on": false,
		"interior_index": 0, "scale_index": 0, "hand_scale": 1.0,
		"doors_open": false, "hood_open": false, "trunk_open": false,
	}


# Build one car slot: instantiate the model, give it private material copies,
# collect part/material lists, then select it so the shared apply functions run
# against this slot's state. The caller adds the slot to car_slots and places it.
func _build_slot(index: int, state: Dictionary) -> Dictionary:
	var slot := _make_empty_slot()
	slot["index"] = index
	if cars_container == null:
		return slot
	var entry: Dictionary = cars[index]
	var path := str(entry.get("file", ""))
	if not ResourceLoader.exists(path):
		push_error("Model not found: " + path)
		return slot
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Failed to load model: " + path)
		return slot
	var inst := packed.instantiate() as Node3D
	if inst == null:
		push_error("Model root is not Node3D: " + path)
		return slot

	var root := Node3D.new()
	root.name = "CarRoot_%d" % car_slots.size()
	root.visible = false
	cars_container.add_child(root)
	slot["root"] = root

	var fit := Node3D.new()
	fit.name = "Fit"
	root.add_child(fit)
	fit.add_child(inst)
	slot["fit"] = fit
	slot["model"] = inst

	_duplicate_instance_materials(inst)
	_collect_wheels(inst, slot["wheels"])
	_collect_doors(inst, slot["doors"])
	_collect_hood_trunk(inst, slot["hood"], slot["trunk"])
	_create_part_hitboxes(slot)

	var bounds := _compute_bounds(inst)
	var size := bounds.size
	if size.z < 0.001:
		push_warning("Model length is near zero: " + path)
	var length := float(entry.get("length", size.z))
	slot["length"] = length
	slot["model_width"] = size.x
	var scale_factor: float = length / max(size.z, 0.001)
	slot["fit_scale"] = scale_factor
	var center := bounds.position + size * 0.5
	var base_offset := Vector3(-center.x, -bounds.position.y, -center.z)
	inst.position = base_offset
	slot["base_offset"] = base_offset
	fit.scale = Vector3.ONE * scale_factor
	slot["roof_y"] = size.y * scale_factor
	_build_slot_shadow(slot)

	# Point the shared globals at this slot early so the tuning loader works
	# against it; _select_slot re-binds everything afterwards.
	car_root = root
	car_fit = fit
	car_model = inst
	car_index = index
	car_length = length
	car_base_offset = base_offset

	_find_paint_materials(inst, slot)
	_scan_light_materials(inst, slot)
	_scan_glass_materials(inst, slot)
	_scan_chrome_materials(inst, slot)
	_scan_interior_materials(inst, slot)
	# Tuning state is per car: reset the globals, load this slot's mods, then
	# hand everything back to the slot.
	tuning_groups = []
	tuning_selection = []
	tuning_group_index = 0
	tuning_base_parts = {}
	tuning_mod_parts = {}
	mods_root = null
	_load_tuning(entry, fit, inst, slot)
	slot["tuning_groups"] = tuning_groups
	slot["tuning_selection"] = tuning_selection
	slot["tuning_group_index"] = tuning_group_index
	slot["tuning_base_parts"] = tuning_base_parts
	slot["tuning_mod_parts"] = tuning_mod_parts
	slot["mods_root"] = mods_root

	slot["state"] = state
	_select_slot(slot)
	_build_car_panel(slot)
	print("Car slot: ", entry.get("name", ""), " wheels=", (slot["wheels"] as Array).size(),
		" doors=", (slot["doors"] as Array).size(), " hood=", (slot["hood"] as Array).size(),
		" trunk=", (slot["trunk"] as Array).size())
	return slot


# Replace the selected car with another model, keeping its settings and pose.
func _load_car(index: int, keep_current_pose := false) -> void:
	if drive_mode:
		_stop_drive()
	index = clampi(index, 0, cars.size() - 1)
	var old := selected_slot
	var old_idx := car_slots.find(old)
	var preserve_pose := keep_current_pose and car_root != null and car_root.visible \
		and not place_pending and not calibration_mode
	var previous_pose := car_root.global_transform if preserve_pose else Transform3D.IDENTITY
	var state := _default_slot_state()
	if not old.is_empty():
		state = (old.get("state", {}) as Dictionary).duplicate(true)
	var slot := _build_slot(index, state)
	if slot.get("root") == null:
		return
	if old_idx >= 0:
		car_slots[old_idx] = slot
	else:
		car_slots.append(slot)
	if not old.is_empty():
		_free_slot_nodes(old)
	_clear_grabs()
	_update_panel_selection()
	if menu_open and menu_mode == "tuning":
		menu_mode = "main"
	if preserve_pose:
		car_root.global_transform = previous_pose
		car_root.visible = true
		place_pending = false
	else:
		place_pending = true
		frames_since_load = 0
	_apply_menu_view()
	_update_hint()


# Spawn another car of the given model into the row beside the existing ones.
func _spawn_car(index: int) -> void:
	if car_slots.size() >= MAX_CARS:
		_update_hint()
		return
	if drive_mode:
		_stop_drive()
	index = clampi(index, 0, cars.size() - 1)
	_ensure_row_basis()
	var state := _default_slot_state()
	if not selected_slot.is_empty():
		# Save first: after changing the scale preset the global scale_index is
		# newer than the slot's stored state, and the new car should inherit it.
		_save_slot_state(selected_slot)
		state["scale_index"] = int((selected_slot["state"] as Dictionary).get("scale_index", 0))
	var slot := _build_slot(index, state)
	if slot.get("root") == null:
		return
	car_slots.append(slot)
	var row_index := car_slots.size() - 1
	var y := floor_y
	_place_slot_in_row(slot, row_index, y)
	_update_panel_selection()
	_update_active_car_row()
	_update_hint()


func _remove_last_car() -> void:
	if car_slots.size() <= 1:
		_update_hint()
		return
	var slot: Dictionary = car_slots[car_slots.size() - 1]
	car_slots.remove_at(car_slots.size() - 1)
	_free_slot_nodes(slot)
	if panel_drag_slot == slot:
		panel_drag_side = ""
		panel_drag_slot = {}
	if slot == selected_slot and not car_slots.is_empty():
		selected_slot = {}
		_select_slot(car_slots[car_slots.size() - 1])
	_update_palette_highlight()
	_update_active_car_row()
	_update_hint()


func _free_slot_nodes(slot: Dictionary) -> void:
	if slot.get("root") != null:
		(slot["root"] as Node3D).queue_free()
	if slot.get("panel") != null:
		(slot["panel"] as Node3D).queue_free()
	if slot.get("leader") != null:
		(slot["leader"] as MeshInstance3D).queue_free()
	if slot.get("shadow") != null:
		(slot["shadow"] as MeshInstance3D).queue_free()
	slot["root"] = null
	slot["panel"] = null
	slot["leader"] = null
	slot["shadow"] = null


# Every material of the instance gets a private duplicate, so tint/chrome/
# interior/headlight edits on one car never leak into another car of the same
# model. Duplicates are shared between surfaces inside this instance only.
func _duplicate_instance_materials(root: Node3D) -> void:
	var cache: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat == null:
				continue
			var id := mat.get_instance_id()
			if cache.has(id):
				mi.set_surface_override_material(s, cache[id])
				continue
			var dup := mat.duplicate()
			cache[id] = dup
			mi.set_surface_override_material(s, dup)


func _save_slot_state(slot: Dictionary) -> void:
	var st := slot["state"] as Dictionary
	st["color_index"] = color_index
	st["finish_index"] = finish_index
	st["saturation_index"] = saturation_index
	st["custom_color_enabled"] = custom_color_enabled
	st["custom_hue"] = custom_hue
	st["custom_sat"] = custom_sat
	st["custom_value"] = custom_value
	st["paint_color_name"] = paint_color_name
	st["tint_index"] = tint_index
	st["chrome_deleted"] = chrome_deleted
	st["headlights_on"] = headlights_on
	st["interior_index"] = interior_index
	st["scale_index"] = scale_index
	st["hand_scale"] = hand_scale
	st["doors_open"] = doors_open
	st["hood_open"] = hood_open
	st["trunk_open"] = trunk_open


func _load_slot_state(slot: Dictionary) -> void:
	var st := slot["state"] as Dictionary
	color_index = int(st.get("color_index", 0))
	finish_index = int(st.get("finish_index", 0))
	saturation_index = int(st.get("saturation_index", 4))
	custom_color_enabled = bool(st.get("custom_color_enabled", false))
	custom_hue = float(st.get("custom_hue", 0.965))
	custom_sat = float(st.get("custom_sat", 0.9))
	custom_value = float(st.get("custom_value", 0.34))
	paint_color_name = str(st.get("paint_color_name", "Пресет"))
	tint_index = int(st.get("tint_index", 0))
	chrome_deleted = bool(st.get("chrome_deleted", false))
	headlights_on = bool(st.get("headlights_on", false))
	interior_index = int(st.get("interior_index", 0))
	scale_index = int(st.get("scale_index", 0))
	hand_scale = float(st.get("hand_scale", 1.0))
	doors_open = bool(st.get("doors_open", false))
	hood_open = bool(st.get("hood_open", false))
	trunk_open = bool(st.get("trunk_open", false))


# Point all shared globals at one slot and re-apply its saved settings.
func _bind_slot(slot: Dictionary) -> void:
	if not selected_slot.is_empty() and selected_slot != slot:
		_save_slot_state(selected_slot)
	selected_slot = slot
	car_root = slot["root"]
	car_fit = slot["fit"]
	car_model = slot["model"]
	paint_shader_mat = slot["paint_mat"]
	paint_surface_found = bool(slot["paint_found"])
	headlight_materials.assign(slot["headlight_mats"])
	glass_materials.assign(slot["glass_mats"])
	glass_base = slot["glass_base"]
	chrome_materials.assign(slot["chrome_mats"])
	chrome_base = slot["chrome_base"]
	interior_materials = slot["interior_mats"]
	interior_originals = slot["interior_orig"]
	door_nodes = slot["doors"]
	hood_nodes = slot["hood"]
	trunk_nodes = slot["trunk"]
	wheel_nodes = slot["wheels"]
	tuning_groups = slot["tuning_groups"]
	tuning_selection = slot["tuning_selection"]
	tuning_group_index = int(slot["tuning_group_index"])
	tuning_base_parts = slot["tuning_base_parts"]
	tuning_mod_parts = slot["tuning_mod_parts"]
	mods_root = slot["mods_root"]
	car_index = int(slot["index"])
	car_length = float(slot["length"])
	car_base_offset = slot["base_offset"]


func _reconcile_body_state() -> void:
	for door in door_nodes:
		var is_open := doors_open or bool(door.get("open", false))
		door["open"] = is_open
		door["target"] = float(door["base"]) + (float(door["angle"]) if is_open else 0.0)
	for panel in hood_nodes:
		panel["target"] = float(panel["base"]) + (float(panel["angle"]) if hood_open else 0.0)
	for panel in trunk_nodes:
		panel["target"] = float(panel["base"]) + (float(panel["angle"]) if trunk_open else 0.0)


func _select_slot(slot: Dictionary) -> void:
	if slot.is_empty() or slot.get("root") == null:
		return
	_bind_slot(slot)
	_load_slot_state(slot)
	_reconcile_body_state()
	_apply_tint()
	_apply_chrome()
	_apply_headlights()
	_apply_interior()
	_apply_color()
	_apply_scale()
	_update_body_availability()
	_update_palette_highlight()
	_update_active_car_row()
	_refresh_paint_ui()
	_update_panel_selection()
	_update_hint()


# A second tap on the selected car's plate lets go of every car: the shared
# globals point at nothing until another car is picked up again.
func _deselect_all() -> void:
	if not selected_slot.is_empty():
		_save_slot_state(selected_slot)
	selected_slot = {}
	car_root = null
	car_fit = null
	car_model = null
	paint_shader_mat = null
	paint_surface_found = false
	headlight_materials.clear()
	glass_materials.clear()
	glass_base.clear()
	chrome_materials.clear()
	chrome_base.clear()
	interior_materials = []
	interior_originals = {}
	door_nodes = []
	hood_nodes = []
	trunk_nodes = []
	wheel_nodes = []
	tuning_groups = []
	tuning_selection = []
	tuning_group_index = 0
	tuning_base_parts = {}
	tuning_mod_parts = {}
	mods_root = null
	car_index = -1
	car_length = 0.0
	car_base_offset = Vector3.ZERO
	panel_drag_side = ""
	panel_drag_slot = {}
	_clear_grabs()
	_update_panel_selection()
	_update_body_availability()
	_update_active_car_row()
	_update_info_visibility()
	_update_hint()


func _ensure_row_basis() -> void:
	if spawn_row_ready:
		return
	var cam_xf := camera.global_transform
	var cam_pos := cam_xf.origin
	var forward := -cam_xf.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0, 0, -1)
	forward = forward.normalized()
	spawn_row_origin = Vector3(cam_pos.x, 0.0, cam_pos.z)
	spawn_row_forward = forward
	spawn_row_right = forward.cross(Vector3.UP).normalized()
	spawn_row_yaw = atan2(forward.x, forward.z)
	spawn_row_ready = true


func _reset_all_cars() -> void:
	if drive_mode:
		_stop_drive()
	drive_speed = 0.0
	spawn_row_ready = false
	_ensure_row_basis()
	for i in range(car_slots.size()):
		_place_slot_in_row(car_slots[i], i)
	place_pending = false


func _slot_row_half_width(slot: Dictionary) -> float:
	var sc: float = float(scale_factors[int((slot["state"] as Dictionary).get("scale_index", 0))])
	return float(slot["model_width"]) * float(slot["fit_scale"]) * sc * 0.5


# Stand one slot at its place in the row: in front of the viewer for the first
# car, then side by side along the row direction. Floor snap decides the Y.
func _place_slot_in_row(slot: Dictionary, row_index: int, y_keep := -999.0) -> void:
	var root: Node3D = slot["root"]
	if root == null:
		return
	# All cars in the row stand at the same centre depth and the same preset
	# scale. Previously every car used its own half-length as the distance, so
	# shorter models stood closer to the viewer and looked larger than longer
	# ones; the gap was also fixed in metres (0.8 m) and looked huge at 1:18.
	var row_dist := 0.0
	var row_scale := 0.0
	for row_slot in car_slots:
		var row_sc: float = float(scale_factors[int((row_slot["state"] as Dictionary).get("scale_index", 0))])
		var row_half_len := float(row_slot["length"]) * row_sc * 0.5
		row_dist = maxf(row_dist, row_half_len + 0.7 + 1.8 * row_sc)
		row_scale = maxf(row_scale, row_sc)
	if row_dist <= 0.0:
		var own_sc: float = float(scale_factors[int((slot["state"] as Dictionary).get("scale_index", 0))])
		row_dist = float(slot["length"]) * own_sc * 0.5 + 0.7 + 1.8 * own_sc
		row_scale = own_sc
	var row_gap := CAR_ROW_GAP * row_scale
	var cum := 0.0
	for i in range(row_index):
		cum += _slot_row_half_width(car_slots[i]) + _slot_row_half_width(car_slots[i + 1]) + row_gap
	var base := spawn_row_origin + spawn_row_forward * row_dist + spawn_row_right * cum
	var y := y_keep if y_keep > -900.0 else floor_y
	root.global_position = Vector3(base.x, y, base.z)
	root.rotation = Vector3(0.0, spawn_row_yaw, 0.0)
	root.visible = true
	place_pending = false


func _load_tuning(entry: Dictionary, fit: Node3D, base_inst: Node3D, slot: Dictionary) -> void:
	var mods_path := str(entry.get("mods", ""))
	if mods_path == "":
		return
	var manifest_path := str(entry.get("mods_manifest", ""))
	if manifest_path == "" or not FileAccess.file_exists(manifest_path):
		push_warning("Tuning manifest not found: " + manifest_path)
		return
	var manifest_text := FileAccess.get_file_as_string(manifest_path)
	if manifest_text.is_empty():
		push_warning("Tuning manifest is empty: " + manifest_path)
		return
	var data: Variant = JSON.parse_string(manifest_text)
	if not (data is Dictionary):
		push_warning("Tuning manifest is not valid JSON: " + manifest_path)
		return
	var groups: Array = (data as Dictionary).get("groups", [])
	if groups.is_empty():
		return
	if not ResourceLoader.exists(mods_path):
		push_warning("Tuning model not found: " + mods_path)
		return
	var packed := load(mods_path) as PackedScene
	if packed == null:
		push_warning("Failed to load tuning model: " + mods_path)
		return
	var mods_inst := packed.instantiate() as Node3D
	if mods_inst == null:
		push_warning("Tuning model root is not Node3D: " + mods_path)
		return

	mods_root = Node3D.new()
	mods_root.name = "TuningParts"
	mods_root.position = car_base_offset
	fit.add_child(mods_root)
	mods_root.add_child(mods_inst)

	tuning_groups = groups
	tuning_selection.clear()
	for g in tuning_groups:
		tuning_selection.append(-1)
	tuning_group_index = 0

	# Base nodes that can be displaced by a tuning option.
	var hide_names: Dictionary = {}
	for g in tuning_groups:
		for p in g.get("parts", []):
			for h in p.get("hide", []):
				hide_names[str(h)] = true
	for hide_name in hide_names.keys():
		var base_node := base_inst.find_child(str(hide_name), true, false)
		if base_node != null and base_node is Node3D:
			tuning_base_parts[str(hide_name)] = base_node

	# Converted tuning parts are root children of the tuning GLB.
	for g in tuning_groups:
		for p in g.get("parts", []):
			var node_name := str(p.get("node", ""))
			if node_name == "":
				continue
			var mod_node := mods_inst.get_node_or_null(NodePath(node_name))
			if mod_node == null:
				mod_node = mods_inst.find_child(node_name, true, false)
			if mod_node != null and mod_node is Node3D:
				tuning_mod_parts[node_name] = mod_node

	_find_paint_materials(mods_inst, slot)
	_apply_tuning()
	_refresh_tuning_ui()
	print("Tuning groups: ", tuning_groups.size(), ", parts: ", tuning_mod_parts.size(), ", base hide nodes: ", tuning_base_parts.size())


func _compute_bounds(root: Node3D) -> AABB:
	var has_any := false
	var min_v := Vector3.ZERO
	var max_v := Vector3.ZERO
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var ab := mi.get_aabb()
			for i in range(8):
				var corner := Vector3(
					ab.position.x + (ab.size.x if (i & 1) != 0 else 0.0),
					ab.position.y + (ab.size.y if (i & 2) != 0 else 0.0),
					ab.position.z + (ab.size.z if (i & 4) != 0 else 0.0)
				)
				var p := xf * corner
				if not has_any:
					min_v = p
					max_v = p
					has_any = true
				else:
					min_v = Vector3(min(min_v.x, p.x), min(min_v.y, p.y), min(min_v.z, p.z))
					max_v = Vector3(max(max_v.x, p.x), max(max_v.y, p.y), max(max_v.z, p.z))
		for child in node.get_children():
			stack.append([child, xf])
	if not has_any:
		return AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	return AABB(min_v, max_v - min_v)


func _find_paint_materials(root: Node, slot: Dictionary) -> void:
	if slot.is_empty() or slot.get("root") == null:
		return
	var paint_mat: ShaderMaterial = slot["paint_mat"]
	if paint_mat == null:
		paint_mat = ShaderMaterial.new()
		paint_mat.shader = load(PAINT_SHADER_PATH)
		paint_mat.set_shader_parameter("flake_normal", load(FLAKE_NORMAL_PATH))
		slot["paint_mat"] = paint_mat
	var found := false
	var material_names: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if mat is BaseMaterial3D:
				var mat_name := str((mat as BaseMaterial3D).resource_name)
				material_names[mat_name] = true
				if mat_name.to_lower().contains("paint"):
					mi.set_surface_override_material(s, paint_mat)
					found = true
	slot["paint_found"] = found
	print("Paint surfaces found: ", found, " — ", material_names.keys())


func _scan_light_materials(root: Node3D, slot: Dictionary) -> void:
	# Emissive surfaces in the front half of the car get their emission boosted
	# by the headlights toggle. The name filter drops interior gauges, buttons
	# and decorative strips that happen to sit on a front-facing mesh.
	var headlight_materials: Array = slot["headlight_mats"]
	headlight_materials.clear()
	var seen: Dictionary = {}
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if not (mat is BaseMaterial3D):
					continue
				var b := mat as BaseMaterial3D
				if not b.emission_enabled:
					continue
				var nm := str(b.resource_name).to_lower()
				var skip := false
				for kw in LIGHT_NAME_EXCLUDES:
					if nm.contains(str(kw)):
						skip = true
						break
				if skip:
					continue
				# Front zone: the surface centre must sit well ahead of the cabin.
				var surface_aabb := mi.mesh.get_aabb()
				if mi.mesh is ArrayMesh:
					var arrays: Array = (mi.mesh as ArrayMesh).surface_get_arrays(s)
					var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					if verts.size() > 0:
						var vmin := verts[0]
						var vmax := verts[0]
						for v in verts:
							vmin = vmin.min(v)
							vmax = vmax.max(v)
						surface_aabb = AABB(vmin, vmax - vmin)
				var centre := xf * (surface_aabb.position + surface_aabb.size * 0.5)
				if centre.z > HEADLIGHT_FRONT_Z:
					continue
				var id := b.get_instance_id()
				if seen.has(id):
					continue
				seen[id] = true
				headlight_materials.append(b)
		for child in node.get_children():
			stack.append([child, xf])
	print("Headlight materials: ", headlight_materials.size())


func _scan_glass_materials(root: Node3D, slot: Dictionary) -> void:
	# Window glass gets the tint; light covers (Glass_..._lights...) stay clear.
	var glass_materials: Array = slot["glass_mats"]
	var glass_base: Dictionary = slot["glass_base"]
	glass_materials.clear()
	glass_base.clear()
	var seen: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var b := mat as BaseMaterial3D
			var nm := str(b.resource_name).to_lower()
			if not nm.begins_with("glass_") or nm.contains("lights"):
				continue
			var id := b.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			glass_base[id] = {"albedo": b.albedo_color, "alpha": b.albedo_color.a}
			glass_materials.append(b)
	print("Glass materials: ", glass_materials.size())


func _scan_chrome_materials(root: Node3D, slot: Dictionary) -> void:
	# Chrome trim (bright metallics named Chrome_*) can be deleted to gloss black.
	var chrome_materials: Array = slot["chrome_mats"]
	var chrome_base: Dictionary = slot["chrome_base"]
	chrome_materials.clear()
	chrome_base.clear()
	var seen: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var b := mat as BaseMaterial3D
			if not str(b.resource_name).to_lower().begins_with("chrome_") or b.metallic <= 0.8:
				continue
			var id := b.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			chrome_base[id] = {"albedo": b.albedo_color, "metallic": b.metallic, "roughness": b.roughness}
			chrome_materials.append(b)
	print("Chrome materials: ", chrome_materials.size())


func _scan_interior_materials(root: Node3D, slot: Dictionary) -> void:
	# Cabin trim: leather and interior plastics recoloured by the "Салон" presets.
	var interior_materials: Array = slot["interior_mats"]
	var interior_originals: Dictionary = slot["interior_orig"]
	interior_materials.clear()
	var seen: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			if not (mat is BaseMaterial3D):
				continue
			var b := mat as BaseMaterial3D
			var nm := str(b.resource_name).to_lower()
			if nm.begins_with("light_") or nm.begins_with("glass_") or nm.begins_with("tire_"):
				continue
			if nm.contains("belt"):
				continue
			var matched := false
			for key in INTERIOR_NAME_KEYS:
				if nm.contains(key):
					matched = true
					break
			if not matched:
				continue
			var id := b.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			if not interior_originals.has(id):
				interior_originals[id] = b.albedo_color
			interior_materials.append(b)
	print("Interior materials: ", interior_materials.size())


func _set_interior_preset(index: int) -> void:
	interior_index = clampi(index, 0, interior_presets.size() - 1)
	_apply_interior()


func _apply_interior() -> void:
	for m in interior_materials:
		var b := m as BaseMaterial3D
		if b == null:
			continue
		if interior_index == 0:
			if interior_originals.has(b.get_instance_id()):
				b.albedo_color = interior_originals[b.get_instance_id()]
		else:
			b.albedo_color = interior_presets[interior_index]["color"]


func _current_paint_color() -> Color:
	var sat_mult := float(saturation_levels[saturation_index])
	if custom_color_enabled:
		return Color.from_hsv(custom_hue, clampf(custom_sat * sat_mult, 0.0, 1.0), custom_value)
	var base: Color = colors[color_index]
	return Color.from_hsv(base.h, clampf(base.s * sat_mult, 0.0, 1.0), base.v)


func _apply_color() -> void:
	if not paint_surface_found or paint_shader_mat == null:
		_refresh_info_ui()
		return
	var c := _current_paint_color()
	var metal := float(finish_metalness[finish_index])
	var rough := float(finish_roughness[finish_index])
	var coat := float(finish_clearcoat[finish_index])
	var coat_rough := float(finish_clearcoat_roughness[finish_index])

	# Face = deep normal-incidence colour, flop = grazing-angle colour.
	var face := c
	var flop := c
	var flop_power := 2.0
	var flop_amount := 0.0
	if finish_index == 2:
		# Metallic: a little travel, stays the proven metallic reference.
		flop = Color.from_hsv(c.h, c.s, clampf(c.v * 1.15 + 0.05, 0.0, 1.0))
		flop_power = 1.8
		flop_amount = 0.25
	elif finish_index == 3:
		# Candy: dark translucent depth at face-on, bright translucent tint on
		# curves; liquid clearcoat + metallic base underneath.
		face = Color.from_hsv(c.h, clampf(c.s * 1.10, 0.0, 1.0), clampf(c.v * 0.68, 0.0, 1.0))
		flop = Color.from_hsv(
			c.h,
			clampf(c.s * 0.84, 0.0, 1.0),
			clampf(c.v * 1.45 + 0.20, 0.0, 1.0)
		)
		flop_power = 1.1
		flop_amount = 1.0
	elif finish_index == 4:
		# Pearl: brightness travel plus a slight cool hue shift at grazing angles.
		flop = Color.from_hsv(
			fposmod(c.h + 0.07, 1.0),
			clampf(c.s * 0.62, 0.0, 1.0),
			clampf(c.v * 1.24 + 0.22, 0.0, 1.0)
		)
		flop = flop.lerp(Color(0.80, 0.76, 0.97), 0.30)
		flop_power = 1.1
		flop_amount = 1.0

	paint_shader_mat.set_shader_parameter("face_color", face)
	paint_shader_mat.set_shader_parameter("flop_color", flop)
	paint_shader_mat.set_shader_parameter("metallic_value", metal)
	paint_shader_mat.set_shader_parameter("roughness_value", rough)
	paint_shader_mat.set_shader_parameter("clearcoat_value", coat)
	paint_shader_mat.set_shader_parameter("clearcoat_roughness_value", coat_rough)
	paint_shader_mat.set_shader_parameter("flop_power", flop_power)
	paint_shader_mat.set_shader_parameter("flop_amount", flop_amount)
	paint_shader_mat.set_shader_parameter("flake_strength", float(finish_flake[finish_index]) if use_flake_normal else 0.0)
	_refresh_info_ui()


func _apply_scale() -> void:
	if car_root == null:
		return
	car_root.scale = Vector3.ONE * float(scale_factors[scale_index]) * hand_scale
	_refresh_info_ui()


func _place_race_car_start() -> void:
	if car_root == null:
		return
	if vr_room_enabled and vr_room_root != null:
		var start_world := vr_room_root.global_transform * vr_track_start
		start_world.y = floor_y
		car_root.global_position = start_world
		var tangent_world := vr_room_root.global_transform.basis * vr_track_start_tangent
		tangent_world.y = 0.0
		if tangent_world.length_squared() > 0.0001:
			car_root.look_at(start_world + tangent_world.normalized(), Vector3.UP)
		car_root.visible = true
		place_pending = false
		return
	_place_car_in_front()


func _place_car_in_front() -> void:
	if car_root == null:
		return
	drive_speed = 0.0
	var cam_xf := camera.global_transform
	var cam_pos := cam_xf.origin
	var forward := -cam_xf.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0, 0, -1)
	forward = forward.normalized()
	var half_len := car_length * float(scale_factors[scale_index]) * 0.5
	# Keep the car an arm's length or more from the viewer; smaller models come closer.
	var front_margin := 0.7 + 1.8 * float(scale_factors[scale_index])
	var target := Vector3(cam_pos.x, floor_y, cam_pos.z) + forward * (half_len + front_margin)
	target.y = floor_y
	car_root.position = target
	var look_target := Vector3(cam_pos.x, floor_y, cam_pos.z)
	if target.distance_to(look_target) > 0.01:
		car_root.look_at(look_target, Vector3.UP)
	if desktop_preview and desktop_preview_yaw != 0.0:
		car_root.rotate_y(deg_to_rad(desktop_preview_yaw))
	if drive_mode:
		_orient_car_for_driving()
	car_root.visible = true
	place_pending = false


func _process(delta: float) -> void:
	_update_doors(delta)
	if drive_mode:
		# Keep the cockpit camera/menu handoff ahead of the UI anchors in this
		# frame. The car transform itself is updated later by _update_drive.
		_update_cockpit_camera(delta)
	_update_race_transition(delta)
	_update_ray_masks()
	_update_pointer(left_ray, left_beam)
	_update_pointer(right_ray, right_beam)
	_update_menu_drag()
	_menu_eye_anchor()
	_update_menu_wrist_anchor()
	_update_car_panels()
	_update_car_panel_drag()
	_update_car_shadows()
	_update_info_visibility()
	if not desktop_preview and recenter_countdown > 0:
		recenter_countdown -= 1
		if recenter_countdown == 0:
			XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	if not desktop_preview and left_beam != null:
		# The pointer stays on at all times: it is the standing reference for
		# where each hand points, not just a hover hint.
		left_beam.visible = true
		right_beam.visible = true
	if place_pending and not calibration_mode:
		frames_since_load += 1
		if camera.global_position.y > 0.3 or frames_since_load > 120:
			_place_pending_cars()
	if car_root == null:
		# Nothing bound: only grip-press selection runs, so a car can be
		# picked up again without aiming at a plate or body part first.
		_update_grab()
		if physics_mode:
			_update_falling(delta)
		return
	if not car_root.visible:
		return

	if physics_mode:
		_update_grab()
		_update_falling(delta)
	else:
		_update_grab()

	if turntable_on and not physics_mode and not drive_mode and grab_offsets.is_empty():
		for slot in car_slots:
			var spin_root: Node3D = slot.get("root")
			if spin_root != null:
				spin_root.rotate_y(TURNTABLE_SPEED * delta)

	if drive_mode:
		_update_drive(delta)
		return

	if not desktop_preview and grab_offsets.is_empty():
		var lv := left_controller.get_vector2("primary")
		if lv.length() > 0.15:
			var cam_basis := camera.global_transform.basis
			var forward := -cam_basis.z
			forward.y = 0.0
			if forward.length_squared() > 0.0001:
				forward = forward.normalized()
				var right := forward.cross(Vector3.UP).normalized()
				# Viewer/world-relative movement: forward always means the direction
				# the viewer is facing, regardless of the car's current rotation.
				var speed := MANUAL_MOVE_SPEED
				var move := (right * lv.x + forward * lv.y) * speed * delta
				car_root.global_position += Vector3(move.x, 0.0, move.z)

		var rv := right_controller.get_vector2("primary")
		if abs(rv.x) > 0.15:
			car_root.rotate_y(-rv.x * 1.8 * delta)


func _on_button_pressed(button_name: String, side: String) -> void:
	if calibration_mode:
		if button_name == "ax_button":
			if side == "right":
				_confirm_floor()
			else:
				_nudge_floor(0.05)
		elif button_name == "by_button":
			if side == "left":
				_nudge_floor(-0.05)
			else:
				_reset_floor_mode()
		elif button_name == "trigger_click":
			if side == "right":
				_click_ray(right_ray)
			else:
				_click_ray(left_ray)
		return
	if drive_mode:
		# Right controller: trigger (gas), grip (brake/reverse), stick (steer).
		# Left grip is the handbrake, left A toggles the cockpit view. A/B must
		# not change car settings mid-race; left stick still toggles the menu.
		if button_name == "ax_button" and side == "left":
			cockpit_view = not cockpit_view
			_update_cockpit_camera(0.0)
			_update_hint()
		elif button_name == "primary_click" and side == "left":
			_set_menu_open(not menu_open)
		elif button_name == "trigger_click" and menu_open:
			if side == "right":
				_click_ray(right_ray)
			else:
				_click_ray(left_ray)
		return
	if button_name == "ax_button":
		if side == "right":
			_next_color()
		else:
			_next_car()
	elif button_name == "by_button":
		if side == "right":
			_next_scale()
		else:
			_place_pending_cars()
	elif button_name == "trigger_click":
		if side == "right":
			_click_ray(right_ray)
		else:
			_click_ray(left_ray)
	elif button_name == "primary_click":
		# Left stick click is the single, explicit menu button.
		if side == "left":
			_set_menu_open(not menu_open)



func _open_developer_telegram() -> void:
	OS.shell_open(DEVELOPER_URL)


func _next_color() -> void:
	_set_color((color_index + 1) % colors.size())


func _next_scale() -> void:
	_set_scale((scale_index + 1) % scale_factors.size())


func _next_car() -> void:
	if cars.is_empty():
		return
	if selected_slot.is_empty():
		# Nothing bound: the next-car button picks the first car of the row.
		if not car_slots.is_empty():
			_select_slot(car_slots[0])
		return
	_set_car((car_index + 1) % cars.size())


func _build_slot_shadow(slot: Dictionary) -> void:
	var root: Node3D = slot.get("root")
	if root == null or cars_container == null:
		return
	var mesh := MeshInstance3D.new()
	mesh.name = "CarShadow"
	var quad := QuadMesh.new()
	var width := maxf(float(slot.get("model_width", 2.0)) * float(slot.get("fit_scale", 1.0)), 0.1)
	var length := maxf(float(slot.get("length", 4.0)), 0.1)
	quad.size = Vector2(width * 1.12, length * 1.12)
	mesh.mesh = quad
	# The quad lies in XY. The shadow transform below applies the -90° X roll
	# together with the car yaw, so the shadow stays horizontal on the surface.
	mesh.material_override = _ensure_shadow_material()
	mesh.visible = false
	cars_container.add_child(mesh)
	slot["shadow"] = mesh


func _ensure_shadow_material() -> StandardMaterial3D:
	if shadow_material != null:
		return shadow_material
	shadow_texture = _make_shadow_texture()
	shadow_material = StandardMaterial3D.new()
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shadow_material.albedo_texture = shadow_texture
	shadow_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	shadow_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shadow_material.render_priority = -1
	return shadow_material


func _make_shadow_texture() -> Texture2D:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(size) * 2.0 - 1.0
			var r := pow(pow(absf(u), 4.0) + pow(absf(v), 4.0), 0.25)
			var alpha := clampf((1.0 - smoothstep(0.50, 1.0, r)) * 0.52, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _update_car_shadows() -> void:
	for slot in car_slots:
		var shadow = slot.get("shadow") as MeshInstance3D
		var root: Node3D = slot.get("root")
		if shadow == null or root == null:
			continue
		var up := root.global_transform.basis.y.normalized()
		var show := root.visible and not calibration_mode and up.dot(Vector3.UP) > 0.35
		shadow.visible = show
		if not show:
			continue
		var car_basis := root.global_transform.basis
		var x_axis := car_basis.x
		x_axis.y = 0.0
		var yaw := 0.0
		if x_axis.length_squared() > 0.0001:
			x_axis = x_axis.normalized()
			yaw = atan2(-x_axis.z, x_axis.x)
		var car_scale := car_basis.get_scale().x
		var surface_y := floor_y
		slot["surface_y"] = surface_y
		var shadow_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
		shadow.global_transform = Transform3D(
			shadow_basis.scaled(Vector3.ONE * car_scale),
			Vector3(root.global_position.x, surface_y + 0.002, root.global_position.z)
		)


func _build_info_ui() -> void:
	info_root = Node3D.new()
	info_root.name = "CarInfo"
	info_root.visible = false
	info_root.position = Vector3(-0.95, 0.08, -1.35)
	camera.add_child(info_root)

	var border := MeshInstance3D.new()
	var border_mesh := QuadMesh.new()
	border_mesh.size = Vector2(0.70, 0.46)
	border.mesh = border_mesh
	var border_mat := _make_ui_material(Color(0.55, 0.60, 0.68, 0.92), true)
	border_mat.render_priority = -1
	border.material_override = border_mat
	border.position = Vector3(0.0, 0.0, -0.002)
	info_root.add_child(border)

	var panel := MeshInstance3D.new()
	var panel_mesh := QuadMesh.new()
	panel_mesh.size = Vector2(0.68, 0.44)
	panel.mesh = panel_mesh
	var panel_mat := _make_ui_material(Color(0.03, 0.04, 0.06, 0.90), true)
	panel_mat.render_priority = -1
	panel.material_override = panel_mat
	info_root.add_child(panel)

	var accent := MeshInstance3D.new()
	var accent_mesh := QuadMesh.new()
	accent_mesh.size = Vector2(0.60, 0.012)
	accent.mesh = accent_mesh
	info_swatch_mat = _make_ui_material(Color.WHITE, false)
	info_swatch_mat.render_priority = -1
	accent.material_override = info_swatch_mat
	accent.position = Vector3(0.0, 0.193, 0.006)
	info_root.add_child(accent)

	info_title_label = _make_ui_label(info_root, "", 30, Vector3(0.0, 0.140, 0.007), 0.0010, Color(1.0, 1.0, 1.0, 0.98))
	info_body_label = _make_ui_label(info_root, "", 25, Vector3(0.0, -0.045, 0.007), 0.00105, Color(0.92, 0.95, 1.0, 0.95))
	info_title_label.render_priority = 1
	info_body_label.render_priority = 1
	_set_info_enabled(false)


func _toggle_info() -> void:
	_set_info_enabled(not info_enabled)


func _set_info_enabled(enabled: bool) -> void:
	info_enabled = enabled
	_refresh_info_ui()
	_update_info_visibility()


func _update_info_visibility() -> void:
	if info_root == null:
		return
	info_root.visible = info_enabled and not selected_slot.is_empty() \
		and car_root != null and car_root.visible and not calibration_mode


func _refresh_info_ui() -> void:
	if info_title_label == null or info_body_label == null:
		return
	if selected_slot.is_empty():
		return
	var idx := int(car_index)
	if idx < 0 or idx >= cars.size():
		return
	var entry: Dictionary = cars[idx]
	info_title_label.text = str(entry.get("name", ""))
	var c := _current_paint_color()
	if info_swatch_mat != null:
		info_swatch_mat.albedo_color = c if paint_surface_found else Color(0.72, 0.04, 0.04)
	var lines := PackedStringArray()
	lines.append("Длина: %s м" % _ru_num(float(entry.get("length", car_length))))
	var width_fallback := float(selected_slot.get("model_width", 2.0)) * float(selected_slot.get("fit_scale", 1.0))
	var height_fallback := float(selected_slot.get("roof_y", 0.0))
	lines.append("Ширина: %s м · Высота: %s м" % [
		_ru_num(float(entry.get("width", width_fallback))),
		_ru_num(float(entry.get("height", height_fallback)))
	])
	var wheelbase := float(entry.get("wheelbase", 0.0))
	if wheelbase > 0.0:
		lines.append("Колёсная база: %s м" % _ru_num(wheelbase))
	lines.append("Масштаб: %s" % str(scale_labels[scale_index]))
	if paint_surface_found:
		lines.append("Цвет: %s · #%s" % [_color_display_name(), c.to_html(false).to_upper()])
		lines.append("Покрытие: %s" % str(finish_labels[finish_index]))
	else:
		lines.append("Цвет: ливрея (фиксированная)")
		lines.append("Покрытие: ливрея")
	info_body_label.text = "\n".join(lines)


func _color_display_name() -> String:
	if custom_color_enabled:
		return paint_color_name
	if color_index >= 0 and color_index < color_labels.size():
		return str(color_labels[color_index])
	return "Пресет"


func _ru_num(value: float, decimals: int = 2) -> String:
	return String.num(value, decimals).replace(".", ",")
