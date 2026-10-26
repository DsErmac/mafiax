extends PanelContainer
## One row in the lobby roster: avatar, nickname, host crown, "you" tag.

@onready var _avatar: TextureRect = %Avatar
@onready var _name: Label = %Name
@onready var _crown: TextureRect = %Crown
@onready var _tag: Label = %Tag
@onready var _speaker: TextureRect = %Speaker
@onready var _add: Button = %AddButton

var peer_id := 0


func setup(id: int, nick: String, is_host: bool, is_me: bool) -> void:
	peer_id = id
	_avatar.texture = load("res://assets/ui/avatar_%d.png" % PlayerNames.color_index(id))
	_name.text = nick
	_crown.visible = is_host
	_tag.visible = is_me
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func set_speaking(on: bool) -> void:
	_speaker.visible = on


## Shows a "+" when this player has an Epic account we can befriend.
func offer_friend(epic_id: String) -> void:
	var fs := Services.node("FriendsService")
	_add.visible = fs.available() and epic_id != "" and not fs.is_friend(epic_id)
	if _add.visible and not _add.pressed.is_connected(_on_add):
		_add.pressed.connect(_on_add.bind(epic_id))


func _on_add(epic_id: String) -> void:
	_add.disabled = true
	_add.text = "..."
	var ok: bool = await Services.node("FriendsService").send_request_async(epic_id)
	_add.text = "OK" if ok else "!"
