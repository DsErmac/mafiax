class_name ChatFilter
extends RefCounted
## Masks common profanity in chat. Matching ignores case, repeated letters and the usual
## look-alike digits/symbols (sh1t, f*ck), but only on whole words so "class" stays "class".

const WORDS := ["fuck", "shit", "bitch", "asshole", "bastard", "dick", "cunt", "slut", "whore", "nigger", "faggot", "retard"]
const LEET := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i", "*": "u"}


static func _normalize(w: String) -> String:
	var out := ""
	var prev := ""
	for ch in w.to_lower():
		var c: String = LEET.get(ch, ch)
		if c != prev:
			out += c
		prev = c
	return out


static func is_bad(word: String) -> bool:
	var n := _normalize(word)
	for b in WORDS:
		if n == _normalize(b) or n == _normalize(b) + "s" or n == _normalize(b) + "ing" or n == _normalize(b) + "er":
			return true
	return false


## Replaces each offending word by asterisks of the same length.
static func clean(text: String) -> String:
	var parts := text.split(" ", true)
	for i in parts.size():
		if is_bad(parts[i].strip_edges().trim_suffix(".").trim_suffix(",").trim_suffix("!").trim_suffix("?")):
			parts[i] = "*".repeat(parts[i].length())
	return " ".join(parts)
