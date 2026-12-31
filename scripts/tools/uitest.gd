extends Node
## Dev tool: checks that a controller can drive the menus.
var args := {}
func _ready() -> void:
	UI.init(); for e in InputMap.action_get_events("ui_accept"): print("PRINT accept ", e.as_text(), " dev ", e.device)
	var b := UI.button("Test", func(): print("PRINT pressed")); add_child(b); b.grab_focus(); await get_tree().create_timer(0.5).timeout; print("PRINT focus ", get_viewport().gui_get_focus_owner(), " window ", get_window().has_focus())
	for on in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_A; e.pressed = on; print("PRINT is accept ", e.is_action("ui_accept")); Input.parse_input_event(e); await get_tree().create_timer(0.1).timeout
	for on in [true, false]: var e := InputEventKey.new(); e.keycode = KEY_ENTER; e.pressed = on; Input.parse_input_event(e); await get_tree().create_timer(0.1).timeout
	get_tree().quit()
