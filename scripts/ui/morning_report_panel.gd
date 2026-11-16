extends CanvasLayer
## The morning announcement: who died in the night and what they said as they died.

@onready var _box: PanelContainer = $Panel
@onready var _text: RichTextLabel = $Panel/VBox/Text
@onready var _recap_button: Button = %RecapButton
@onready var _close_button: Button = %CloseButton

var _match: MatchController
var _report: MorningReport


func _ready() -> void:
	_fix_layer.call_deferred()
	_close_button.pressed.connect(func() -> void: _box.visible = false)
	get_viewport().size_changed.connect(_layout)
	_layout.call_deferred()


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var half_width := minf(270.0, (view.x - 24.0) / 2.0)
	var top := 220.0 if view.x < 600.0 else 128.0
	_box.offset_left = -half_width
	_box.offset_right = half_width
	_box.offset_top = top
	_box.offset_bottom = minf(top + 260.0, view.y - 24.0)


func bind_casebook(casebook: CanvasLayer) -> void:
	_recap_button.pressed.connect(func() -> void:
		_box.visible = false
		casebook.open_recap())


func bind(report: MorningReport, controller: MatchController) -> void:
	_match = controller
	_report = report
	report.report_received.connect(_on_report)
	controller.phase_changed.connect(func(p: Phase.Id) -> void:
		_box.visible = _box.visible and (p == Phase.Id.MORNING or p == Phase.Id.DAY))
	_box.visible = false


func _on_report(entries: Array) -> void:
	_text.clear()
	if entries.is_empty():
		_text.append_text("Nobody died last night.")
	for e in entries:
		_text.append_text("[b]%s[/b] was killed in the night.\n" % _name(e.id))
		if e.sentence != "":
			_text.append_text("  Last words: \"%s\"\n" % str(e.sentence).replace("[", "[lb]"))
		else:
			_text.append_text("  They said nothing.\n")
	_text.append_text("[i]Last words are what a dying person claimed - not proof.[/i]")
	_box.visible = true
	_layout()


func _name(id: int) -> String:
	return PlayerNames.of(id)


## Godot quirk: a CanvasLayer's `layer` loaded from a nested scene does not always reorder
## the layers until it is assigned again at runtime.
func _fix_layer() -> void:
	var l := layer
	layer = l + 1
	layer = l
