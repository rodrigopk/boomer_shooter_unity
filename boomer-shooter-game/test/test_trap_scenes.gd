extends GutTest

## Wiring and art checks for the trap scenes (ADR-0035, ADR-0028). They pin links and
## import rules, not looks.

const TEXTURE_DIR := "res://assets/textures/"
const TEXTURES: Array[String] = [
	"traps/rusted_metal", "traps/spike_base", "traps/pressure_plate", "traps/chain",
	"blood/boot_print", "blood/screen_blood", "blood/screen_blood_light", "blood/blood_splash",
]
const SCENES: Dictionary[String, Array] = {
	"res://scenes/traps/swinging_blade.tscn":
		["data", "hazard", "motion_sound", "hit_sound", "pivot", "arm", "blade"],
	"res://scenes/traps/spike_trap.tscn":
		["data", "hazard", "motion_sound", "hit_sound", "spikes"],
	"res://scenes/traps/pressure_plate.tscn": ["trigger_area", "plate_mesh", "click_sound"],
}


func test_scenes_have_every_export_assigned() -> void:
	for path: String in SCENES:
		var root: Node = _instantiate(path)
		if root == null:
			continue
		for property: String in SCENES[path]:
			assert_not_null(root.get(property), "%s: %s" % [path, property])


func test_areas_only_look_for_actors() -> void:
	for path: String in SCENES:
		var root: Node = _instantiate(path)
		if root == null:
			continue
		var areas: Array[Node] = root.find_children("*", "Area3D", true, false)
		assert_gt(areas.size(), 0)
		for area: Area3D in areas:
			assert_eq(area.collision_layer, 0)
			assert_eq(area.collision_mask, 6)


func test_traps_never_block_movement() -> void:
	for path: String in SCENES:
		var root: Node = _instantiate(path)
		if root == null:
			continue
		assert_eq(root.find_children("*", "CollisionObject3D", true, false).size(),
			root.find_children("*", "Area3D", true, false).size())
		for shape: CSGShape3D in root.find_children("*", "CSGShape3D", true, false):
			assert_false(shape.use_collision)


func test_blade_shapes_build() -> void:
	# A self-crossing polygon loads fine but silently builds no mesh.
	var blade: Node = _instantiate("res://scenes/traps/swinging_blade.tscn")
	add_child(blade)
	await wait_process_frames(2)
	for shape: CSGShape3D in blade.find_children("*", "CSGShape3D", true, false):
		var mesh := shape.get_meshes()[1] as Mesh if shape.get_meshes().size() > 1 else null
		assert_true(mesh != null and mesh.get_surface_count() > 0, String(shape.name))
	remove_child(blade)


func test_textures_are_visible_and_on_palette() -> void:
	var palette: Dictionary[int, bool] = _load_palette()
	assert_eq(palette.size(), 32)
	for texture_name: String in TEXTURES:
		var texture := load(TEXTURE_DIR + texture_name + ".png") as Texture2D
		assert_not_null(texture, texture_name)
		if texture == null:
			continue
		var image: Image = texture.get_image()
		var opaque: int = 0
		var off_palette: int = 0
		for y: int in image.get_height():
			for x: int in image.get_width():
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.0:
					opaque += 1
					if pixel.a < 1.0 or not palette.has(pixel.to_rgba32()):
						off_palette += 1
		assert_gt(opaque, 0, texture_name)
		assert_eq(off_palette, 0, texture_name)


func _instantiate(path: String) -> Node:
	var packed: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	assert_not_null(packed, path)
	return autofree(packed.instantiate()) if packed != null else null


func _load_palette() -> Dictionary[int, bool]:
	var colors: Dictionary[int, bool] = {}
	var text: String = FileAccess.get_file_as_string("res://assets/palettes/dawnbringer_32.gpl")
	for line: String in text.split("\n"):
		var parts: PackedStringArray = line.replace("\t", " ").split(" ", false)
		if parts.size() >= 3 and parts[0].is_valid_int():
			colors[Color8(int(parts[0]), int(parts[1]), int(parts[2])).to_rgba32()] = true
	return colors
