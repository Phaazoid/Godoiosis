# Every gas has a look (#508), and room in the shaders that draw it (#1324). GasLook.for_kind falls back
# to a blank look with a push_error when a kind's file is missing, so a new Gas.Kind added without its
# .tres would draw as steam-white and pass every other test. This is where that reds instead.
extends GdUnitTestSuite


func test_every_kind_has_its_own_look_file() -> void:
	for kind: Gas.Kind in Gas.Kind.values():
		var path := GasLook.FOLDER + Gas.name_of(kind) + ".tres"
		assert_bool(ResourceLoader.exists(path)).override_failure_message(
			"Gas.Kind.%s has no look at %s" % [Gas.name_of(kind), path]).is_true()
		assert_object(load(path) as GasLook).override_failure_message(
			"%s is not a GasLook" % path).is_not_null()


func test_every_look_carries_a_four_tone_palette_and_a_known_shape() -> void:
	for kind: Gas.Kind in Gas.Kind.values():
		var look := GasLook.for_kind(kind)
		assert_int(look.palette().size()).is_equal(4)
		assert_bool(GasPuffArt.SIZES.has(look.puff_shape)).override_failure_message(
			"%s's puff shape has no sizes to draw at" % Gas.name_of(kind)).is_true()
		var frames := GasPuffArt.extra_frames(look.extra, look.palette())
		assert_int(frames.size()).override_failure_message(
			"%s's extra draws no frames" % Gas.name_of(kind)).is_greater(0)
		assert_int(GasPuffArt.EXTRA_BASE + frames.size()).override_failure_message(
			"%s's extra has more frames than its stride holds" % Gas.name_of(kind)).is_less_equal(GasPuffArt.STRIDE)


# Every per-kind uniform array holds every kind (#1324): GasMirror fills them from Gas.Kind.size(), and
# an array shorter than that is a fault no headless run can see -- nothing here renders. Read off the
# shader source, entries per kind declared beside each name.
const PER_KIND_UNIFORMS := {
	"res://Classes/presentation/gas_puff.gdshaderinc": {"boil_seconds": 1, "bob": 1, "sway": 1, "curl": 1, "mote_idle": 1},
	"res://Classes/presentation/gas_floor.gdshader": {"palettes": 4, "patterns": 1},
	"res://Classes/presentation/gas_film.gdshader": {"colors": 1, "shapes": 1, "palettes": 4, "patterns": 1, "strikes_by_kind": 1},
}


func test_every_per_kind_shader_array_holds_every_kind() -> void:
	var sized := RegEx.create_from_string("uniform\\s+\\w+\\s+(\\w+)\\[(\\d+)\\]")
	for path: String in PER_KIND_UNIFORMS:
		var source := FileAccess.get_file_as_string(path)
		var found := {}
		for m: RegExMatch in sized.search_all(source):
			found[m.get_string(1)] = int(m.get_string(2))
		var wanted: Dictionary = PER_KIND_UNIFORMS[path]
		for uniform: String in wanted:
			assert_bool(found.has(uniform)).override_failure_message(
				"%s no longer declares %s as a sized array" % [path, uniform]).is_true()
			var need: int = Gas.Kind.size() * int(wanted[uniform])
			assert_int(int(found.get(uniform, 0))).override_failure_message("%s's %s holds %d, and %d kinds need %d"
				% [path, uniform, int(found.get(uniform, 0)), Gas.Kind.size(), need]).is_greater_equal(need)


# The cap under the arrays (#1427): GasMirror's cells texture carries a cell's kinds as one byte of flags
# (Gas.kind_mask into an RGBA8 channel), so a ninth kind would wrap silently, and widening the arrays
# above would not help. Every kind present at once must still fit the byte.
func test_every_kind_fits_the_cells_texture_byte() -> void:
	var all := 0
	for kind: Gas.Kind in Gas.Kind.values():
		all = Gas.with_level(all, kind, Gas.Level.THIN)
	assert_int(Gas.kind_mask(all)).override_failure_message(
		"%d gas kinds need a %d-bit kind mask, and GasMirror's cells texture packs it in one byte: widen that packing (and the shaders that read it) before adding a kind"
			% [Gas.Kind.size(), Gas.Kind.size()]).is_less_equal(0xFF)


func test_every_drawing_fits_the_shared_canvas() -> void:
	for kind: Gas.Kind in Gas.Kind.values():
		var look := GasLook.for_kind(kind)
		for size: Vector2i in GasPuffArt.SIZES[look.puff_shape]:
			assert_bool(size.x <= GasPuffArt.LAYER_SIZE.x and size.y <= GasPuffArt.LAYER_SIZE.y) \
				.override_failure_message("a %s puff of %s overflows the %s canvas"
					% [Gas.name_of(kind), size, GasPuffArt.LAYER_SIZE]).is_true()
		for frame in GasPuffArt.extra_frames(look.extra, look.palette()):
			assert_bool(frame.get_width() <= GasPuffArt.LAYER_SIZE.x and frame.get_height() <= GasPuffArt.LAYER_SIZE.y) \
				.is_true()


# Every taste value of a film gas is a slider (#1460, #1538): each field of these groups has a Look row, and
# each row names a real field. A field added without its row would be tunable only by hand.
const ROW_GROUPS := ["Tile film", "Shimmer", "Heat curls", "Strikes"]

func test_every_film_value_has_a_look_row() -> void:
	var rows := {}
	for row in GasLook.ROWS:
		rows[row["prop"]] = true
	var look := GasLook.new()
	var group := ""
	var checked := 0
	for prop in look.get_property_list():
		if prop.usage & PROPERTY_USAGE_GROUP:
			group = prop.name
		elif prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and ROW_GROUPS.has(group):
			assert_bool(rows.has(prop.name)).override_failure_message("GasLook.%s has no row in ROWS" % prop.name).is_true()
			checked += 1
	assert_int(checked).override_failure_message("none of the groups were found; vacuous").is_greater(ROW_GROUPS.size())
	for prop: String in rows:
		assert_bool(prop in look).override_failure_message("a row names GasLook.%s, which is not there" % prop).is_true()
