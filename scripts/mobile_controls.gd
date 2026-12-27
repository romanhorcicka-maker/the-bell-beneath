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
	"attack": "cross",
	"guard": "square",
	"interact": "circle",
	"style": "triangle",
}
const BUTTON_SPACING := 1.05
const CONTROL_BUTTON_RADIUS := 0.72
const TOUCH_RADIUS := 1.12
const TOUCH_CENTER_DEADZONE := 0.66

var overlay: Control
var button_centers: Dictionary = {}
var active_buttons: Dictionary = {}
var active_keycodes: Dictionary = {}
var button_radius := 32.0
var next_style_key := KEY_2
var controls_enabled := false


func _ready() -> void:
	layer = 20
	if _has_touch_input():
		_enable_controls()
		if OS.has_feature("web"):
			_install_web_fullscreen_handler()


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
			if not _is_portrait():
				_update_touch(touch.index, touch.position)
		else:
			_release_touch(touch.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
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


func _install_web_fullscreen_handler() -> void:
	JavaScriptBridge.eval("""
(() => {
	const viewport = document.querySelector('meta[name="viewport"]');
	if (viewport) {
		viewport.content = "width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover";
	}
	let requestPending = false;
	document.addEventListener("pointerdown", () => {
		if (requestPending || document.fullscreenElement) {
			return;
		}
		const root = document.documentElement;
		const request = root.requestFullscreen || root.webkitRequestFullscreen;
		if (!request) {
			console.info("Fullscreen is unavailable; rotate the phone and hide browser bars manually.");
			return;
		}
		requestPending = true;
		Promise.resolve(request.call(root, { navigationUI: "hide" })).then(() => {
			if (screen.orientation && screen.orientation.lock
					&& matchMedia("(orientation: portrait)").matches) {
				return screen.orientation.lock("landscape").catch((error) => {
					console.info("Landscape orientation lock is unavailable; rotate the phone manually.", error);
				});
			}
		}).catch((error) => {
			console.info("Fullscreen was blocked; tap again or hide browser bars manually.", error);
		}).finally(() => {
			requestPending = false;
		});
	}, { capture: true });
})()
""")


func _layout_controls() -> void:
	if overlay == null:
		return
	var viewport_size := overlay.size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = get_viewport().get_visible_rect().size
	button_radius = minf(minf(viewport_size.y * 0.17, viewport_size.x / 13.0), 66.0)
	var margin := button_radius * 0.15
	var center_y := viewport_size.y - button_radius * 1.8
	var pad_center := Vector2(margin + button_radius * 2.8, center_y)
	var face_center := Vector2(viewport_size.x - margin - button_radius * 2.8, center_y)
	var spacing := button_radius * BUTTON_SPACING
	button_centers = {
		"left": pad_center + Vector2(-spacing, 0.0),
		"right": pad_center + Vector2(spacing, 0.0),
		"jump": pad_center + Vector2(0.0, -spacing),
		"dodge": pad_center + Vector2(0.0, spacing),
		"style": face_center + Vector2(0.0, -spacing),
		"guard": face_center + Vector2(-spacing, 0.0),
		"interact": face_center + Vector2(spacing, 0.0),
		"attack": face_center + Vector2(0.0, spacing),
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
			"TAP TO ENTER FULLSCREEN", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 46,
			Color(0.96, 0.92, 0.82))
		overlay.draw_string(font, Vector2(overlay.size.x * 0.5, panel_position.y + 180.0),
			"ROTATE PHONE IF NEEDED", HORIZONTAL_ALIGNMENT_CENTER, -1.0, 32,
			Color(0.9, 0.83, 0.67, 0.85))
		return
	var tray_height := radius * 3.8
	overlay.draw_rect(Rect2(0.0, overlay.size.y - tray_height, overlay.size.x, tray_height),
		Color(0.025, 0.035, 0.045, 0.32))
	_draw_dpad()
	for button_name in button_centers:
		if button_name in ["left", "right", "jump", "dodge"]:
			continue
		var center: Vector2 = button_centers[button_name]
		var pressed := active_buttons.values().has(button_name)
		var fill := Color(0.17, 0.17, 0.20, 0.96)
		var outline := Color(1.0, 0.83, 0.52, 0.98) if pressed else Color(0.76, 0.77, 0.79, 0.82)
		overlay.draw_circle(center, radius * CONTROL_BUTTON_RADIUS, fill)
		overlay.draw_arc(center, radius * CONTROL_BUTTON_RADIUS, 0.0, TAU, 32, outline, 2.5, true)
		_draw_face_symbol(center, str(BUTTON_LABELS[button_name]), pressed)


func _draw_dpad() -> void:
	var center: Vector2 = (button_centers["left"] + button_centers["right"]) * 0.5
	var arm_width := button_radius * 0.92
	var arm_length := button_radius * 2.55
	var pad_rect := Rect2(center - Vector2(arm_width, arm_length) * 0.5,
		Vector2(arm_width, arm_length))
	var cross_rect := Rect2(center - Vector2(arm_length, arm_width) * 0.5,
		Vector2(arm_length, arm_width))
	overlay.draw_rect(pad_rect, Color(0.13, 0.14, 0.17, 0.98))
	overlay.draw_rect(cross_rect, Color(0.13, 0.14, 0.17, 0.98))
	overlay.draw_rect(pad_rect, Color(0.66, 0.68, 0.71, 0.8), false, 2.0)
	overlay.draw_rect(cross_rect, Color(0.66, 0.68, 0.71, 0.8), false, 2.0)
	overlay.draw_circle(center, button_radius * 0.36, Color(0.20, 0.21, 0.24))
	for button_name in ["left", "right", "jump", "dodge"]:
		var button_center: Vector2 = button_centers[button_name]
		if active_buttons.values().has(button_name):
			overlay.draw_circle(button_center, button_radius * CONTROL_BUTTON_RADIUS,
				Color(0.96, 0.76, 0.39, 0.42))
		_draw_direction_arrow(button_center, button_name, Color(0.91, 0.91, 0.90))


func _draw_face_symbol(center: Vector2, symbol: String, pressed: bool) -> void:
	var symbol_color: Color
	match symbol:
		"triangle":
			symbol_color = Color(0.37, 0.84, 0.58)
		"circle":
			symbol_color = Color(0.92, 0.38, 0.41)
		"cross":
			symbol_color = Color(0.42, 0.65, 0.96)
		_:
			symbol_color = Color(0.91, 0.49, 0.76)
	if pressed:
		symbol_color = Color.WHITE
	var size := button_radius * 0.32
	match symbol:
		"triangle":
			var triangle := PackedVector2Array([
				center + Vector2(0.0, -size),
				center + Vector2(size * 0.88, size * 0.68),
				center + Vector2(-size * 0.88, size * 0.68),
			])
			overlay.draw_polyline(PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]]),
				symbol_color, 4.0, true)
		"circle":
			overlay.draw_arc(center, size * 0.8, 0.0, TAU, 32, symbol_color, 4.0, true)
		"cross":
			overlay.draw_line(center + Vector2(-size * 0.7, -size * 0.7),
				center + Vector2(size * 0.7, size * 0.7), symbol_color, 5.0, true)
			overlay.draw_line(center + Vector2(size * 0.7, -size * 0.7),
				center + Vector2(-size * 0.7, size * 0.7), symbol_color, 5.0, true)
		_:
			var square := Rect2(center - Vector2.ONE * size * 0.65, Vector2.ONE * size * 1.3)
			overlay.draw_rect(square, symbol_color, false, 4.0)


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
	var size := button_radius * 0.28
	var tip := center + direction * size
	var base := center - direction * size * 0.65
	overlay.draw_line(base - perpendicular * size * 0.75, tip, color, 4.0, true)
	overlay.draw_line(tip, base + perpendicular * size * 0.75, color, 4.0, true)
	overlay.draw_line(base - perpendicular * size * 0.75,
		base + perpendicular * size * 0.75, color, 4.0, true)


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
	var dpad_center: Vector2 = (button_centers["left"] + button_centers["right"]) * 0.5
	var face_center: Vector2 = (button_centers["guard"] + button_centers["interact"]) * 0.5
	var center_deadzone := button_radius * TOUCH_CENTER_DEADZONE
	if position.distance_to(dpad_center) < center_deadzone \
			or position.distance_to(face_center) < center_deadzone:
		return ""
	var selected := ""
	var best_distance := button_radius * TOUCH_RADIUS
	for button_name in button_centers:
		var distance: float = position.distance_to(button_centers[button_name])
		if distance < best_distance:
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
