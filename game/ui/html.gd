extends RefCounted
## The little HTML the prototype's prompts, area names and menus were written
## in — <b>, <em>, <span style="color:…">, <br>, character entities — read
## into runs of text so they can be laid out the way the browser did: spaces
## collapse (a no-break space doesn't), a line starts and ends without them.

const ENTITIES := {"nbsp": "\u00a0", "larr": "←", "rarr": "→", "mdash": "—", "ndash": "–", "middot": "·",
	"thinsp": "\u2009", "times": "×", "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "hellip": "…"}


## "&#8314;" and "&rarr;" as the characters they are
static func decode(s: String) -> String:
	if not s.contains("&"):
		return s
	var out := ""
	var i := 0
	while i < s.length():
		var ch := s[i]
		if ch == "&":
			var j := s.find(";", i)
			if j > i and j - i < 10:
				var name := s.substr(i + 1, j - i - 1)
				if name.begins_with("#"):
					out += String.chr(int(name.substr(1)))
					i = j + 1
					continue
				if ENTITIES.has(name):
					out += ENTITIES[name]
					i = j + 1
					continue
		out += ch
		i += 1
	return out


## [{text, tag, color}] — tag is "" for the element's own text, "b", "em",
## "span" or "br"; text is decoded but not yet collapsed
static func runs(html: String) -> Array:
	var out: Array = []
	var stack: Array = []           # [tag, color]
	var i := 0
	var buf := ""
	while i < html.length():
		if html[i] == "<":
			var j := html.find(">", i)
			var tag := html.substr(i + 1, j - i - 1).strip_edges()
			_flush(out, buf, stack)
			buf = ""
			if tag.begins_with("/"):
				if not stack.is_empty():
					stack.pop_back()
			elif tag == "br" or tag.begins_with("br "):
				out.append({"text": "", "tag": "br", "color": ""})
			else:
				var name := tag.split(" ")[0]
				var col := ""
				var m := tag.find("color:")
				if m >= 0:
					col = tag.substr(m + 6).split(";")[0].split("\"")[0].strip_edges()
				stack.append([name, col])
			i = j + 1
			continue
		buf += html[i]
		i += 1
	_flush(out, buf, stack)
	return out


static func _flush(out: Array, buf: String, stack: Array) -> void:
	if buf != "":
		var top: Array = stack.back() if not stack.is_empty() else ["", ""]
		out.append({"text": decode(buf), "tag": top[0], "color": top[1]})


## CSS white-space: normal, on a run list: runs of ordinary spaces become one,
## a no-break space stays, and the line has none at its start or end
static func collapse(rs: Array) -> Array:
	var out: Array = []
	var prev_space := true            # the start of the line counts as a space
	for r in rs:
		if r.tag == "br":
			out.append(r)
			prev_space = true
			continue
		var t := ""
		for ch in String(r.text):
			var sp := ch == " " or ch == "\n" or ch == "\t"
			if sp:
				if prev_space:
					continue
				t += " "
				prev_space = true
			else:
				t += ch
				prev_space = false
		out.append({"text": t, "tag": r.tag, "color": r.color})
	# no space at the end of the line
	for k in range(out.size() - 1, -1, -1):
		if out[k].tag == "br":
			continue
		var t2: String = out[k].text
		if t2.ends_with(" "):
			out[k].text = t2.substr(0, t2.length() - 1)
		if out[k].text != "" or t2 != "":
			break
	return out


## the element's own text as the browser's textContent of its own text nodes,
## whitespace (no-break spaces too) run together and trimmed
static func own_text(rs: Array) -> String:
	var t := ""
	for r in rs:
		if r.tag == "":
			t += r.text
	var out := ""
	var sp := false
	for ch in t:
		if ch == " " or ch == "\u00a0" or ch == "\u2009" or ch == "\n" or ch == "\t":
			sp = true
			continue
		if sp and out != "":
			out += " "
		sp = false
		out += ch
	return out
