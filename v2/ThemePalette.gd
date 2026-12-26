extends RefCounted

const INK = Color("101b28")
const INK_SOFT = Color("16273a")
const GOLD = Color("ffd56b")
const GOLD_DEEP = Color("d99126")
const CREAM = Color("fff5dc")
const CRIMSON = Color("e84545")
const EMERALD = Color("3be8b0")

const THEMES = {
	"nile": {
		"bg": "res://art/v2/bg_nile.jpg",
		"ground_fill": Color("c48546"),
		"ground_dark": Color("7d4c23"),
		"ground_top": Color("4ca653"),
		"ground_top_hi": Color("82d46e"),
		"trim": Color("208a9c"),
		"accent": Color("ffd56b"),
		"tint": Color(1.0, 0.98, 0.94, 0.0),
		"silhouette": Color("2a5d66")
	},
	"meroe": {
		"bg": "res://art/v2/bg_meroe.jpg",
		"ground_fill": Color("c2763b"),
		"ground_dark": Color("783c1c"),
		"ground_top": Color("ebb05b"),
		"ground_top_hi": Color("ffe19c"),
		"trim": Color("9e3d28"),
		"accent": Color("ffc857"),
		"tint": Color(0.95, 0.45, 0.18, 0.08),
		"silhouette": Color("6b3526")
	},
	"savanna": {
		"bg": "res://art/v2/bg_savanna.jpg",
		"ground_fill": Color("9e6b3b"),
		"ground_dark": Color("5e3a1e"),
		"ground_top": Color("6fa83e"),
		"ground_top_hi": Color("b0d658"),
		"trim": Color("c78a32"),
		"accent": Color("ffe270"),
		"tint": Color(1.0, 0.92, 0.65, 0.05),
		"silhouette": Color("475e34")
	},
	"storm": {
		"bg": "res://art/v2/bg_savanna.jpg",
		"ground_fill": Color("545c6b"),
		"ground_dark": Color("2c323d"),
		"ground_top": Color("7a8599"),
		"ground_top_hi": Color("a6b4cc"),
		"trim": Color("c96a2c"),
		"accent": Color("ff9e44"),
		"tint": Color(0.08, 0.12, 0.24, 0.48),
		"silhouette": Color("1f293b")
	},
	"omdurman": {
		"bg": "res://art/v2/bg_omdurman.jpg",
		"ground_fill": Color("5c4b47"),
		"ground_dark": Color("2f2424"),
		"ground_top": Color("9c816d"),
		"ground_top_hi": Color("d4b89c"),
		"trim": Color("d99126"),
		"accent": Color("ffd56b"),
		"tint": Color(0.06, 0.09, 0.22, 0.16),
		"silhouette": Color("19243b")
	},
	"omdurman_day": {
		"bg": "res://art/v2/bg_omdurman_day.jpg",
		"ground_fill": Color("7d746b"),
		"ground_dark": Color("47423e"),
		"ground_top": Color("e0b228"),
		"ground_top_hi": Color("ffe175"),
		"trim": Color("21242b"),
		"accent": Color("ffd56b"),
		"tint": Color(1.0, 0.98, 0.94, 0.0),
		"silhouette": Color("4a4540")
	},
	"omdurman_night": {
		"bg": "res://art/v2/bg_omdurman_night.jpg",
		"ground_fill": Color("434957"),
		"ground_dark": Color("21252e"),
		"ground_top": Color("7a8599"),
		"ground_top_hi": Color("b8c4d9"),
		"trim": Color("d99126"),
		"accent": Color("ffd56b"),
		"tint": Color(0.04, 0.07, 0.18, 0.12),
		"silhouette": Color("19243b")
	}
}

static func make_font() -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Tahoma", "Noto Sans Arabic", "Segoe UI", "Arial", "sans-serif"])
	f.font_weight = 700
	return f

static func make_panel_style(fill: Color, radius := 20, border := Color(GOLD, 0.65), border_w := 2, shadow := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border_w)
	s.border_color = border
	if shadow > 0:
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 3)
	return s
