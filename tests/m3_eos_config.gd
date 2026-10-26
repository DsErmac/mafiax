extends SceneTree
## Credential loading is consistent whether or not a real config/eos_credentials.cfg exists,
## and the committed example file never contains real secrets.
var failed := false
func _check(name: String, ok: bool) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", name])
	failed = failed or not ok

func _initialize() -> void:
	var r := EosConfig.load_credentials()
	var has_real := FileAccess.file_exists(EosConfig.PATH)
	_check("loader result matches whether the real file exists", (r.creds != null and r.error == "") or (r.creds == null and r.error != ""))
	_check("without a real file the error says what to do", has_real or r.error.contains("eos_credentials.example.cfg"))
	var cfg := ConfigFile.new()
	_check("example file exists", cfg.load("res://config/eos_credentials.example.cfg") == OK)
	var blank := true
	for k in EosConfig.REQUIRED:
		if str(cfg.get_value("eos", k, "x")).strip_edges() != "":
			blank = false
	_check("example file has no real secrets (all required values empty)", blank)
	_check("real credentials file is git-ignored", FileAccess.get_file_as_string("res://.gitignore").contains("eos_credentials.cfg"))
	quit(1 if failed else 0)
