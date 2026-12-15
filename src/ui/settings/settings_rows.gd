class_name SettingsRows
extends RefCounted
## Builders for settings rows. Every row is a full-width button, so menus work the same
## with touch, mouse, keyboard and controller (d-pad moves focus, A/Cross presses).

const ROW_HEIGHT: float = 52.0


## A button that shows "label: value" and calls `on_press` when pressed.
static func button(parent: Control, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## A column for one settings tab, named for its tab title.
static func column(title: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = title
	box.add_theme_constant_override(&"separation", 6)
	return box


## First focusable control under `node`, or null.
static func first_focusable(node: Node) -> Control:
	for child: Node in node.get_children():
		var c: Control = child as Control
		if c != null and c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL:
			return c
		var deeper: Control = first_focusable(child)
		if deeper != null:
			return deeper
	return null
