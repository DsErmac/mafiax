class_name EosConfig
extends RefCounted
## Loads EOS credentials from a git-ignored ConfigFile. See config/eos_credentials.example.cfg.

const PATH := "res://config/eos_credentials.cfg"
const REQUIRED := ["product_id", "sandbox_id", "deployment_id", "client_id", "client_secret"]


## Returns {"creds": HCredentials or null, "error": String}.
static func load_credentials() -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(PATH)
	if err != OK:
		return {"creds": null, "error": "Missing %s (copy config/eos_credentials.example.cfg)" % PATH}
	for key in REQUIRED:
		if str(cfg.get_value("eos", key, "")).strip_edges() == "":
			return {"creds": null, "error": "eos_credentials.cfg: '%s' is empty" % key}
	var c := HCredentials.new()
	c.product_name = str(cfg.get_value("eos", "product_name", "MafiaX"))
	c.product_version = str(cfg.get_value("eos", "product_version", "0.1"))
	c.product_id = cfg.get_value("eos", "product_id")
	c.sandbox_id = cfg.get_value("eos", "sandbox_id")
	c.deployment_id = cfg.get_value("eos", "deployment_id")
	c.client_id = cfg.get_value("eos", "client_id")
	c.client_secret = cfg.get_value("eos", "client_secret")
	c.encryption_key = str(cfg.get_value("eos", "encryption_key", ""))
	return {"creds": c, "error": ""}
