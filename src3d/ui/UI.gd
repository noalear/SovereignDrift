## SD2UI -- the look of Sovereign Drift II's interface in one place: the
## palette, the fonts, the Theme every screen shares, and small factories
## for the pieces screens are made of (panels, headings, buttons, bars).
##
## Nothing here knows about the game.  Screens build themselves from these
## helpers so the whole interface changes together.
class_name SD2UI
extends RefCounted

const FONT_HEAD := "res://assets/fonts/Orbitron.ttf"
const FONT_BODY := "res://assets/fonts/Rajdhani-Medium.ttf"
const FONT_LABEL := "res://assets/fonts/Rajdhani-SemiBold.ttf"

# The palette: deep navy glass, cold cyan light, amber for anything that
# wants a look, red for danger, green for good news.
const INK := Color(0.94, 0.97, 1.0)
const DIM := Color(0.68, 0.77, 0.9)
const MUTE := Color(0.46, 0.54, 0.68)
const FAINT := Color(0.3, 0.37, 0.5)
const CYAN := Color(0.38, 0.86, 1.0)
const CYAN_DEEP := Color(0.12, 0.42, 0.66)
const AMBER := Color(1.0, 0.76, 0.42)
const RED := Color(1.0, 0.36, 0.33)
const GREEN := Color(0.45, 0.95, 0.62)
const VIOLET := Color(0.72, 0.58, 1.0)
const GLASS := Color(0.016, 0.036, 0.075, 0.88)
const GLASS_SOLID := Color(0.02, 0.045, 0.09, 0.97)
const GLASS_SOFT := Color(0.03, 0.07, 0.13, 0.62)
const GLASS_LIT := Color(0.07, 0.2, 0.36, 0.92)
const WELL := Color(0.006, 0.016, 0.036, 0.9)
const EDGE := Color(0.45, 0.75, 1.0, 0.24)
const EDGE_STRONG := Color(0.5, 0.82, 1.0, 0.5)
const EDGE_LIT := Color(0.62, 0.92, 1.0, 0.92)
const SHADOW := Color(0, 0, 0, 0.45)

# Whose side something is on, as the player sees it.
const REL_OWN := Color(0.42, 0.9, 1.0)
const REL_ALLY := Color(0.5, 0.95, 0.6)
const REL_ENEMY := Color(1.0, 0.38, 0.34)
const REL_NEUTRAL := Color(0.75, 0.78, 0.84)
const REL_RESOURCE := Color(1.0, 0.8, 0.45)

# Text sizes, at the 1920x1080 design size.
const SIZE_TINY := 13
const SIZE_SMALL := 15
const SIZE_BODY := 18
const SIZE_LABEL := 20
const SIZE_HEAD := 24
const SIZE_TITLE := 34
const SIZE_HERO := 54

static var _theme: Theme = null
static var _fonts := {}
static var _used := {}        # picture instance id -> Rect2 of its drawn part


## Body, label, head (Orbitron, bold and spaced) and caps (small spaced
## capitals) fonts.  The engine's own font stands in for a missing file.
## Drop everything cached in statics.  Called once on the way out: the
## engine crashes if a static still holds a Resource when scripts unload.
static func release() -> void:
	_theme = null
	_fonts.clear()
	_used.clear()
	SD2GameUI.screen_factories.clear()
	SD2Settings.release()


## The part of a picture that is not empty, so a ship fills its tile
## whatever margin its portrait was rendered with.  Found once per picture.
static func used_rect(tex: Texture2D) -> Rect2:
	var whole := Rect2(Vector2.ZERO, tex.get_size())
	var key := tex.get_instance_id()
	if _used.has(key):
		return _used[key]
	var found := whole
	var img := tex.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		var r := Rect2(img.get_used_rect())
		# sizes can differ when the picture is stored smaller than it reports
		var k := whole.size / Vector2(img.get_size())
		r = Rect2(r.position * k, r.size * k)
		if r.size.x >= 4.0 and r.size.y >= 4.0:
			found = r
	_used[key] = found
	return found


## Draw a ship's picture inside `box`, as large as fits (`fill` of the box).
static func draw_portrait(ci: CanvasItem, tex: Texture2D, box: Rect2, tone: Color = Color.WHITE, fill: float = 0.92) -> void:
	var src := used_rect(tex)
	var s := minf(box.size.x / src.size.x, box.size.y / src.size.y) * fill
	var ts := src.size * s
	ci.draw_texture_rect_region(tex, Rect2(box.position + (box.size - ts) * 0.5, ts), src, tone)


static func font(which: String = "body") -> Font:
	if _fonts.is_empty():
		var body := load(FONT_BODY) as Font if ResourceLoader.exists(FONT_BODY) else null
		var label := load(FONT_LABEL) as Font if ResourceLoader.exists(FONT_LABEL) else null
		var head := load(FONT_HEAD) as Font if ResourceLoader.exists(FONT_HEAD) else null
		var fb: Font = ThemeDB.fallback_font
		_fonts["body"] = body if body != null else fb
		_fonts["label"] = label if label != null else _fonts["body"]
		var hv := FontVariation.new()
		hv.base_font = head if head != null else _fonts["label"]
		if head != null:
			hv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("weight"): 700}
		hv.spacing_glyph = 2
		_fonts["head"] = hv
		var cv := FontVariation.new()
		cv.base_font = _fonts["label"]
		cv.spacing_glyph = 2
		_fonts["caps"] = cv
		var nv := FontVariation.new()       # numbers that do not jiggle as they count
		nv.base_font = _fonts["label"]
		nv.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
		_fonts["num"] = nv
	return _fonts.get(which, _fonts["body"])


## A flat box with the interface's cut corners.
static func box(bg: Color, edge: Color = EDGE, border: int = 1, cut: int = 6, margin: float = 10.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(cut)
	sb.corner_detail = 1                # one segment a corner: a chamfer, not a curve
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	return sb


## A panel's glass: dark, a thin edge, a soft shadow under it.
static func glass(solid: bool = false, cut: int = 8, margin: float = 14.0) -> StyleBoxFlat:
	var sb := box(GLASS_SOLID if solid else GLASS, EDGE, 1, cut, margin)
	sb.shadow_color = SHADOW
	sb.shadow_size = 10
	return sb


## The one Theme every SD2 screen uses.
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = SIZE_BODY

	# Labels
	t.set_font("font", "Label", font("body"))
	t.set_font_size("font_size", "Label", SIZE_BODY)
	t.set_color("font_color", "Label", DIM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.55))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("label"))
	t.set_font_size("normal_font_size", "RichTextLabel", SIZE_BODY)
	t.set_font_size("bold_font_size", "RichTextLabel", SIZE_BODY)
	t.set_color("default_color", "RichTextLabel", DIM)

	# Buttons
	t.set_font("font", "Button", font("label"))
	t.set_font_size("font_size", "Button", SIZE_LABEL)
	t.set_color("font_color", "Button", DIM)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", FAINT)
	t.set_color("icon_normal_color", "Button", DIM)
	t.set_color("icon_hover_color", "Button", INK)
	t.set_constant("h_separation", "Button", 8)
	var bn := box(Color(0.03, 0.07, 0.13, 0.86), EDGE, 1, 5, 9.0)
	bn.content_margin_left = 16.0
	bn.content_margin_right = 16.0
	var bh := bn.duplicate() as StyleBoxFlat
	bh.bg_color = GLASS_LIT
	bh.border_color = EDGE_LIT
	var bp := bh.duplicate() as StyleBoxFlat
	bp.bg_color = Color(0.12, 0.34, 0.56, 0.95)
	var bd := bn.duplicate() as StyleBoxFlat
	bd.bg_color = Color(0.02, 0.035, 0.06, 0.7)
	bd.border_color = Color(EDGE, 0.12)
	var bf := box(Color(0, 0, 0, 0), Color(1.0, 0.92, 0.7, 0.85), 2, 5, 9.0)
	bf.draw_center = false
	bf.expand_margin_left = 2.0
	bf.expand_margin_right = 2.0
	bf.expand_margin_top = 2.0
	bf.expand_margin_bottom = 2.0
	for cls in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", cls, bn)
		t.set_stylebox("hover", cls, bh)
		t.set_stylebox("pressed", cls, bp)
		t.set_stylebox("hover_pressed", cls, bp)
		t.set_stylebox("disabled", cls, bd)
		t.set_stylebox("focus", cls, bf)
	t.set_font("font", "OptionButton", font("label"))
	t.set_font_size("font_size", "OptionButton", SIZE_BODY)
	t.set_color("font_color", "OptionButton", INK)
	t.set_color("font_hover_color", "OptionButton", INK)
	t.set_color("font_focus_color", "OptionButton", INK)

	# A quieter button for toolbars and lists: no box until it is lit.
	var fn := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4, 6.0)
	var fh := box(Color(0.1, 0.26, 0.44, 0.55), Color(EDGE_LIT, 0.5), 1, 4, 6.0)
	var fp := box(Color(0.12, 0.34, 0.56, 0.9), EDGE_LIT, 1, 4, 6.0)
	t.set_type_variation("FlatButton", "Button")
	t.set_stylebox("normal", "FlatButton", fn)
	t.set_stylebox("hover", "FlatButton", fh)
	t.set_stylebox("pressed", "FlatButton", fp)
	t.set_stylebox("hover_pressed", "FlatButton", fp)
	t.set_stylebox("disabled", "FlatButton", fn)
	t.set_font_size("font_size", "FlatButton", SIZE_BODY)

	# Tabs along the top of a screen.
	t.set_type_variation("TabButton", "Button")
	var tn := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, 10.0)
	tn.border_width_bottom = 2
	tn.border_color = Color(EDGE, 0.2)
	tn.content_margin_left = 18.0
	tn.content_margin_right = 18.0
	var th := tn.duplicate() as StyleBoxFlat
	th.bg_color = Color(0.1, 0.26, 0.44, 0.35)
	th.border_color = EDGE_STRONG
	var tp := tn.duplicate() as StyleBoxFlat
	tp.bg_color = Color(0.1, 0.3, 0.5, 0.55)
	tp.border_color = CYAN
	tp.border_width_bottom = 3
	t.set_stylebox("normal", "TabButton", tn)
	t.set_stylebox("hover", "TabButton", th)
	t.set_stylebox("pressed", "TabButton", tp)
	t.set_stylebox("hover_pressed", "TabButton", tp)
	t.set_stylebox("disabled", "TabButton", tn)
	t.set_font("font", "TabButton", font("caps"))
	t.set_font_size("font_size", "TabButton", SIZE_BODY)
	t.set_color("font_color", "TabButton", MUTE)
	t.set_color("font_pressed_color", "TabButton", INK)

	# The big rows of the main and pause menus.
	t.set_type_variation("MenuRow", "Button")
	var mn := box(Color(0.02, 0.05, 0.1, 0.0), Color(0, 0, 0, 0), 0, 0, 12.0)
	mn.border_width_left = 3
	mn.border_color = Color(EDGE, 0.3)
	mn.content_margin_left = 22.0
	mn.content_margin_right = 26.0
	var mh := mn.duplicate() as StyleBoxFlat
	mh.bg_color = Color(0.08, 0.24, 0.42, 0.7)
	mh.border_color = CYAN
	mh.border_width_left = 5
	var mp := mh.duplicate() as StyleBoxFlat
	mp.bg_color = Color(0.14, 0.38, 0.62, 0.85)
	var mf := mh.duplicate() as StyleBoxFlat
	mf.bg_color = Color(0.08, 0.24, 0.42, 0.7)
	mf.border_color = Color(1.0, 0.92, 0.7)
	t.set_stylebox("normal", "MenuRow", mn)
	t.set_stylebox("hover", "MenuRow", mh)
	t.set_stylebox("pressed", "MenuRow", mp)
	t.set_stylebox("disabled", "MenuRow", mn)
	t.set_stylebox("focus", "MenuRow", mf)
	t.set_font("font", "MenuRow", font("caps"))
	t.set_font_size("font_size", "MenuRow", 26)
	t.set_color("font_color", "MenuRow", DIM)

	# Panels
	t.set_stylebox("panel", "PanelContainer", glass())
	t.set_stylebox("panel", "Panel", glass())
	t.set_type_variation("Well", "PanelContainer")
	t.set_stylebox("panel", "Well", box(WELL, Color(EDGE, 0.14), 1, 4, 8.0))
	t.set_type_variation("Soft", "PanelContainer")
	t.set_stylebox("panel", "Soft", box(GLASS_SOFT, Color(EDGE, 0.16), 1, 5, 10.0))
	t.set_type_variation("Solid", "PanelContainer")
	t.set_stylebox("panel", "Solid", glass(true))
	t.set_type_variation("Bare", "PanelContainer")
	t.set_stylebox("panel", "Bare", StyleBoxEmpty.new())

	# Text entry
	var en := box(Color(0.02, 0.05, 0.1, 0.92), EDGE, 1, 3, 8.0)
	var ef := en.duplicate() as StyleBoxFlat
	ef.border_color = EDGE_LIT
	for cls in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", cls, en)
		t.set_stylebox("focus", cls, ef)
		t.set_stylebox("read_only", cls, en)
		t.set_font("font", cls, font("label"))
		t.set_font_size("font_size", cls, SIZE_LABEL)
		t.set_color("font_color", cls, INK)
		t.set_color("font_placeholder_color", cls, MUTE)
		t.set_color("caret_color", cls, CYAN)
		t.set_color("selection_color", cls, Color(CYAN, 0.35))

	# Sliders and progress
	var groove := box(Color(0.02, 0.05, 0.1, 0.95), Color(EDGE, 0.3), 1, 3, 0.0)
	groove.content_margin_top = 4.0
	groove.content_margin_bottom = 4.0
	var fill := box(Color(CYAN, 0.75), Color(0, 0, 0, 0), 0, 3, 0.0)
	fill.content_margin_top = 4.0
	fill.content_margin_bottom = 4.0
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := _knob(INK, 18)
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", _knob(Color(1.0, 0.95, 0.8), 20))
	t.set_icon("grabber_disabled", "HSlider", _knob(MUTE, 18))
	t.set_stylebox("background", "ProgressBar", box(WELL, Color(EDGE, 0.3), 1, 3, 0.0))
	t.set_stylebox("fill", "ProgressBar", box(Color(CYAN, 0.8), Color(0, 0, 0, 0), 0, 3, 0.0))
	t.set_font("font", "ProgressBar", font("num"))
	t.set_font_size("font_size", "ProgressBar", SIZE_SMALL)
	t.set_color("font_color", "ProgressBar", INK)

	# Check boxes drawn as switches
	t.set_font("font", "CheckButton", font("label"))
	t.set_font("font", "CheckBox", font("label"))
	t.set_color("font_color", "CheckButton", DIM)
	t.set_color("font_hover_color", "CheckButton", INK)
	t.set_color("font_pressed_color", "CheckButton", INK)
	t.set_color("font_color", "CheckBox", DIM)
	t.set_color("font_hover_color", "CheckBox", INK)
	t.set_color("font_pressed_color", "CheckBox", INK)
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	t.set_icon("checked_disabled", "CheckButton", _switch(true, 0.4))
	t.set_icon("unchecked_disabled", "CheckButton", _switch(false, 0.4))
	t.set_icon("checked", "CheckBox", _tick(true))
	t.set_icon("unchecked", "CheckBox", _tick(false))
	for cls in ["CheckButton", "CheckBox"]:
		t.set_stylebox("normal", cls, fn)
		t.set_stylebox("hover", cls, fh)
		t.set_stylebox("pressed", cls, fn)
		t.set_stylebox("hover_pressed", cls, fh)
		t.set_stylebox("disabled", cls, fn)
		t.set_stylebox("focus", cls, bf)

	# Scroll bars: a thin line that brightens under the mouse
	for cls in ["VScrollBar", "HScrollBar"]:
		var sbg := box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 3, 0.0)
		sbg.content_margin_left = 4.0
		sbg.content_margin_right = 4.0
		sbg.content_margin_top = 4.0
		sbg.content_margin_bottom = 4.0
		t.set_stylebox("scroll", cls, sbg)
		t.set_stylebox("scroll_focus", cls, sbg)
		t.set_stylebox("grabber", cls, box(Color(EDGE, 0.45), Color(0, 0, 0, 0), 0, 3, 0.0))
		t.set_stylebox("grabber_highlight", cls, box(Color(CYAN, 0.8), Color(0, 0, 0, 0), 0, 3, 0.0))
		t.set_stylebox("grabber_pressed", cls, box(INK, Color(0, 0, 0, 0), 0, 3, 0.0))

	# Pop-up lists
	var pm := glass(true, 5, 8.0)
	t.set_stylebox("panel", "PopupMenu", pm)
	t.set_stylebox("hover", "PopupMenu", box(GLASS_LIT, Color(0, 0, 0, 0), 0, 3, 4.0))
	t.set_font("font", "PopupMenu", font("label"))
	t.set_font_size("font_size", "PopupMenu", SIZE_BODY)
	t.set_color("font_color", "PopupMenu", DIM)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_stylebox("panel", "TooltipPanel", glass(true, 4, 8.0))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font("font", "TooltipLabel", font("body"))

	# Separators
	var sep := StyleBoxLine.new()
	sep.color = Color(EDGE, 0.22)
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	var vsep := StyleBoxLine.new()
	vsep.color = Color(EDGE, 0.22)
	vsep.thickness = 1
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)
	t.set_constant("separation", "HSeparator", 10)
	t.set_constant("separation", "VSeparator", 10)

	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("separation", "HBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 8)
	t.set_constant("v_separation", "GridContainer", 8)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t


static func _knob(c: Color, size: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var mid := Vector2(size, size) * 0.5 - Vector2(0.5, 0.5)
	for y in size:
		for x in size:
			# a diamond, to match the cut corners
			var d := absf(x - mid.x) + absf(y - mid.y)
			var a := clampf(size * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(c, a))
	return ImageTexture.create_from_image(img)


static func _switch(on: bool, alpha: float = 1.0) -> ImageTexture:
	var w := 44
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track := Color(0.1, 0.36, 0.56, 0.95 * alpha) if on else Color(0.05, 0.09, 0.16, 0.95 * alpha)
	var edge := Color(CYAN, 0.9 * alpha) if on else Color(EDGE, 0.5 * alpha)
	var knob := Color(INK, alpha) if on else Color(MUTE, alpha)
	var kx := w - 12 if on else 11
	for y in h:
		for x in w:
			var c := Color(0, 0, 0, 0)
			var inside := x >= 1 and x < w - 1 and y >= 3 and y < h - 3
			if inside:
				c = track
				if x == 1 or x == w - 2 or y == 3 or y == h - 4:
					c = edge
			if absf(x - kx) <= 7 and y >= 5 and y < h - 5:
				c = knob
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func _tick(on: bool) -> ImageTexture:
	var s := 20
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var c := Color(0.02, 0.05, 0.1, 0.95)
			if x == 0 or y == 0 or x == s - 1 or y == s - 1:
				c = Color(CYAN, 0.9) if on else Color(EDGE, 0.6)
			elif on and x >= 5 and x < s - 5 and y >= 5 and y < s - 5:
				c = CYAN
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# Pieces

static func label(text: String, size: int = SIZE_BODY, color: Color = DIM, which: String = "body") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(which))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A screen or panel title in Orbitron.
static func heading(text: String, size: int = SIZE_HEAD, color: Color = INK) -> Label:
	return label(text, size, color, "head")


## Small spaced capitals over a group of things.
static func caption(text: String, color: Color = MUTE, size: int = SIZE_SMALL) -> Label:
	var l := label(text.to_upper(), size, color, "caps")
	return l


static func number(text: String, size: int = SIZE_LABEL, color: Color = INK) -> Label:
	return label(text, size, color, "num")


## Wrapped body text.
static func para(text: String, size: int = SIZE_BODY, color: Color = DIM) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, on_press: Callable = Callable(), variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	if not variation.is_empty():
		b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if on_press.is_valid():
		b.pressed.connect(on_press)
	wire_sounds(b)
	return b


## Hover and click sounds, if the game has its Sfx autoload.
static func wire_sounds(b: BaseButton) -> void:
	b.mouse_entered.connect(func(): if not b.disabled: sound("ui_hover", 0.5))
	b.focus_entered.connect(func(): sound("ui_hover", 0.4))
	b.pressed.connect(func(): sound("ui_click", 0.6))


## The audio module's names for the interface's sounds.
const SOUND_NAMES := {"ui_confirm": "ui_queue", "ui_deny": "ui_error", "ui_good": "ui_queue", "ui_notify": "ui_tab", "ui_open": "ui_tab", "ui_tick": "ui_click", "ui_hover": ""}


static func sound(id: String, volume: float = 0.6) -> void:
	var real: String = SOUND_NAMES.get(id, id)
	if not real.is_empty():
		SD2Audio.ui(real, volume)


static func panel(variation: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	if not variation.is_empty():
		p.theme_type_variation = variation
	return p


static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func grid(columns: int, sep: int = 8) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", sep)
	g.add_theme_constant_override("v_separation", sep)
	return g


static func margin(all: int, child: Control = null) -> MarginContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, all)
	if child != null:
		m.add_child(child)
	return m


static func spacer(expand: bool = true, min_size: Vector2 = Vector2.ZERO) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func scroll(child: Control, horizontal: bool = false) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func hsep() -> HSeparator:
	return HSeparator.new()


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Amounts the way the HUD writes them: 950, 1,250, 12.4k, 3.2M.
static func amount(v: float) -> String:
	var a := absf(v)
	var sgn := "-" if v < 0.0 else ""
	if a >= 1000000.0:
		return "%s%.1fM" % [sgn, a / 1000000.0]
	if a >= 100000.0:
		return "%s%dk" % [sgn, int(a / 1000.0)]
	if a >= 10000.0:
		return "%s%.1fk" % [sgn, a / 1000.0]
	var n := int(round(a))
	if n >= 1000:
		return "%s%d,%03d" % [sgn, n / 1000, n % 1000]
	return "%s%d" % [sgn, n]


## A signed rate per minute: +120, -35.
static func rate(v: float) -> String:
	if absf(v) < 0.05:
		return "0"
	return ("+" if v > 0.0 else "-") + amount(absf(v))


## Seconds as 0:42 or 12:05, or 1:02:33 past the hour.
static func clock(seconds: float) -> String:
	var s := int(maxf(seconds, 0.0))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


## Health colours: green, amber under 60%, red under 30%.
static func health_color(frac: float) -> Color:
	if frac < 0.3:
		return RED
	if frac < 0.6:
		return AMBER
	return GREEN


static func relation_color(rel: String) -> Color:
	match rel:
		"own": return REL_OWN
		"ally": return REL_ALLY
		"enemy": return REL_ENEMY
		"resource": return REL_RESOURCE
	return REL_NEUTRAL
