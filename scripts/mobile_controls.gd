extends CanvasLayer

signal button_pressed(button_name: String, keycode: int)
signal button_released(button_name: String, keycode: int)

const BUTTON_KEYS := {
	"left": KEY_LEFT,
	"right": KEY_RIGHT,
	"jump": KEY_SPACE,
	"dodge": KEY_SHIFT,
	"attack": KEY_J,
	"guard": KEY_Q,
	"interact": KEY_E,
}
const BUTTON_LABELS := {
	"attack": "ATTACK",
	"guard": "GUARD",
	"interact": "USE",
	"style": "STYLE",
}

var overlay: Control
var button_centers: Dictionary = {}
var active_buttons: Dictionary = {}
var active_keycodes: Dictionary = {}
var button_radius := 32.0
var next_style_key := KEY_2
var controls_enabled := false
var orientation_lock_requested := false


func _ready() -> void:
	layer = 20
	if _has_touch_input():
		_enable_controls()


func _has_touch_input() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval(
			"navigator.maxTouchPoints > 0 || window.matchMedia('(pointer: coarse)').matches",
			true
		))
	return DisplayServer.is_touchscreen_available()


func _enable_controls() -> void:
	if overlay != null:
		return
	controls_enabled = true
	overlay = Control.new()
	overlay.name = "MobileTouchOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_controls)
	overlay.resized.connect(_layout_controls)
	add_child(overlay)
	_layout_controls()


func _input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _is_portrait():
				_try_landscape_orientation()
			else:
				_update_touch(touch.index, touch.position)
		else:
			_release_touch(touch.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _is_portrait():
			_update_touch(drag.index, drag.position)
		get_viewport().set_input_as_handled()


func is_button_pressed(button_name: String) -> bool:
	return active_buttons.values().has(button_name)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_all()


func _is_portrait() -> bool:
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("window.matchMedia('(orientation: portrait)').matches", true))
	return overlay != null and overlay.size.x < overlay.size.y


func _try_landscape_orientation() -> void:
	if orientation_lock_requested or not OS.has_feature("web"):
		return
	orientation_lock_requested = true
	JavaScriptBridge.eval("""
(() => {
	const lockLandscape = () => {
		if (!screen.orientation || !screen.orientation.lock) {
			console.info("Landscape orientation lock is unavailable; rotate the phone manually.");
			return;
		}
		screen.orientation.lock("landscape").catch((error) => {
			console.info("Landscape orientation lock failed; rotate the phone manually.", error);
		});
	};
	const root = document.documentElement;
	if (document.fullscreenElement) {
		lockLandscape();
	} else if (root.requestFullscreen) {
		root.requestFullscreen().then(lockLandscape, (error) => {
			console.info("Fullscreen is unavailable; rotate the phone manually.", error);
			lockLandscape();
		});
	} else {
		lockLandscape();
	}
})()
""")


func _layout_controls() -> void:
	if overlay == null:
		return
	var viewport_size := overlay.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = get_viewport().get_visible_rect().size
	button_radius = minf(minf(viewport_size.y * 0.12, viewport_size.x / 16.4), 50.0)
	var margin := button_radius * 0.2
	var bottom := viewport_size.y - margin - button_radius
	var left_start := margin + button_radius
	var right_end := viewport_size.x - margin - button_radius
	button_centers = {
		"left": Vector2(left_start, bottom),
		"jump": Vector2(left_start + button_radius * 2.0, bottom),
		"dodge": Vector2(left_start + button_radius * 4.0, bottom),
		"right": Vector2(left_start + button_radius * 6.0, bottom),
		"style": Vector2(right_end - button_radius * 6.0, bottom),
		"interact": Vector2(right_end - button_radius * 4.0, bottom),
		"guard": Vector2(right_end - button_radius * 2.0, bottom),
		"attack": Vector2(right_end, bottom),
	}
	overlay.queue_redraw()


func _draw_controls() -> void:
	var font := ThemeDB.fallback_font
	var radius := button_radius
	if _is_portrait():
		var panel_size := Vector2(overlay.size.x * 0.9, 280.0)
		var panel_position := (overlay.size - panel_size) * 0.5
		overlay.draw_rect(Rect2(panel_position, panel_size), Color(0.025, 0.035, 0.045, 0.9))
		overlay.draw_string(font, Vector2(overlay.size.x * 0.5, panel_position.y + 105.0),
			"TAP TO TRY LANDSCAPE", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 52,
			Color(0.96, 0.92, 0.82))
		overlay.draw_string(font, Vector2(overlay.size.x * 0.5, panel_position.y + 180.0),
			"OR TURN YOUR PHONE SIDEWAYS", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 32,
			Color(0.9, 0.83, 0.67, 0.85))
		return
	var tray_height := radius * 2.0 + radius * 0.4
	overlay.draw_rect(Rect2(0.0, overlay.size.y - tray_height, overlay.size.x, tray_height),
		Color(0.025, 0.035, 0.045, 0.32))
	for button_name in button_centers:
		var center: Vector2 = button_centers[button_name]
		var pressed := active_buttons.values().has(button_name)
		var fill := Color(0.22, 0.16, 0.10, 0.82) if pressed else Color(0.035, 0.045, 0.06, 0.52)
		var outline := Color(0.96, 0.76, 0.39, 0.95) if pressed else Color(0.78, 0.75, 0.67, 0.68)
		overlay.draw_circle(center, radius, fill)
		overlay.draw_arc(center, radius, 0.0, TAU, 32, outline, 2.5, true)
		if button_name in ["left", "right", "jump", "dodge"]:
			_draw_direction_arrow(center, button_name, Color(0.96, 0.92, 0.82))
		else:
			var label: String = BUTTON_LABELS[button_name]
			var font_size := int(radius * 0.38)
			var label_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
				font_size).x
			overlay.draw_string(font, center + Vector2(-label_width * 0.5, font_size * 0.34),
				label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.96, 0.92, 0.82))


func _draw_direction_arrow(center: Vector2, button_name: String, color: Color) -> void:
	var direction: Vector2
	match button_name:
		"left":
			direction = Vector2.LEFT
		"right":
			direction = Vector2.RIGHT
		"jump":
			direction = Vector2.UP
		_:
			direction = Vector2.DOWN
	var perpendicular := Vector2(-direction.y, direction.x)
	var points := PackedVector2Array([
		center + direction * button_radius * 0.48,
		center + direction * button_radius * 0.12 + perpendicular * button_radius * 0.34,
		center + direction * button_radius * 0.12 + perpendicular * button_radius * 0.12,
		center - direction * button_radius * 0.48 + perpendicular * button_radius * 0.12,
		center - direction * button_radius * 0.48 - perpendicular * button_radius * 0.12,
		center + direction * button_radius * 0.12 - perpendicular * button_radius * 0.12,
		center + direction * button_radius * 0.12 - perpendicular * button_radius * 0.34,
	])
	overlay.draw_colored_polygon(points, color)


func _update_touch(index: int, position: Vector2) -> void:
	var next_button := _button_at(position)
	var current_button: String = active_buttons.get(index, "")
	if current_button == next_button:
		return
	if not current_button.is_empty():
		button_released.emit(current_button, int(active_keycodes[index]))
		active_buttons.erase(index)
		active_keycodes.erase(index)
	if not next_button.is_empty():
		var keycode := _key_for_button(next_button)
		active_buttons[index] = next_button
		active_keycodes[index] = keycode
		button_pressed.emit(next_button, keycode)
	if overlay != null:
		overlay.queue_redraw()


func _button_at(position: Vector2) -> String:
	var selected := ""
	var best_distance := button_radius * 1.18
	for button_name in button_centers:
		var distance: float = position.distance_to(button_centers[button_name])
		if distance <= best_distance:
			selected = button_name
			best_distance = distance
	return selected


func _key_for_button(button_name: String) -> int:
	if button_name == "style":
		var keycode := next_style_key
		match keycode:
			KEY_2:
				next_style_key = KEY_3
			KEY_3:
				next_style_key = KEY_1
			_:
				next_style_key = KEY_2
		return keycode
	return BUTTON_KEYS[button_name]


func _release_touch(index: int) -> void:
	if not active_keycodes.has(index):
		return
	button_released.emit(active_buttons[index], int(active_keycodes[index]))
	active_keycodes.erase(index)
	active_buttons.erase(index)
	if overlay != null:
		overlay.queue_redraw()


func _release_all() -> void:
	for index in active_keycodes.keys():
		_release_touch(int(index))
