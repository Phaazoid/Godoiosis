extends HBoxContainer
class_name WeatherSymbol

# A weather's symbol (#1690): its family's icon, and one mark per step of Weather.STRENGTH. The family
# is the look's `fall` (WeatherLook.for_kind); Thunderstorm is the one kind with an icon of its own.
# Shared by Mission Select's dev gallery and the pre-mission CONDITIONS box. Placeholder art.

const CLEAR_ICON := preload("res://Art/Icons/WeatherIcons/Clear.png")
const MARK := preload("res://Art/Icons/WeatherIcons/StrengthMark.png")
const FALL_ICONS: Dictionary[WeatherLook.Fall, Texture2D] = {
	WeatherLook.Fall.RAIN: preload("res://Art/Icons/WeatherIcons/Rain.png"),
	WeatherLook.Fall.SNOW: preload("res://Art/Icons/WeatherIcons/Snow.png"),
	WeatherLook.Fall.FOG: preload("res://Art/Icons/WeatherIcons/Fog.png"),
	WeatherLook.Fall.AURORA: preload("res://Art/Icons/WeatherIcons/Aurora.png"),
	WeatherLook.Fall.SAND: preload("res://Art/Icons/WeatherIcons/Dust.png"),
	WeatherLook.Fall.ASH: preload("res://Art/Icons/WeatherIcons/Ash.png"),
}
const KIND_ICONS: Dictionary[Weather.Kind, Texture2D] = {
	Weather.Kind.THUNDERSTORM: preload("res://Art/Icons/WeatherIcons/Thunderstorm.png"),
}


static func icon_of(kind: Weather.Kind) -> Texture2D:
	if KIND_ICONS.has(kind):
		return KIND_ICONS[kind]
	var look := WeatherLook.for_kind(kind)
	return CLEAR_ICON if look == null else FALL_ICONS[look.fall]


# `scale` is in icon pixels: 1 draws the 16px art at 16 design units.
static func make(kind: Weather.Kind, scale: int = 1) -> WeatherSymbol:
	var symbol := WeatherSymbol.new()
	symbol.add_theme_constant_override("separation", 1)
	symbol.tooltip_text = Weather.display_name(kind)
	symbol.mouse_filter = Control.MOUSE_FILTER_PASS
	symbol.add_child(_rect(icon_of(kind), scale))
	var marks := VBoxContainer.new()
	marks.alignment = BoxContainer.ALIGNMENT_END
	marks.add_theme_constant_override("separation", -scale)   # the marks share their outlines
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	symbol.add_child(marks)
	for i in Weather.STRENGTH.get(kind, 0):
		marks.add_child(_rect(MARK, scale))
	return symbol


static func _rect(texture: Texture2D, scale: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = texture.get_size() * scale
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
