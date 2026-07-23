class_name ChatMarkdown
extends RefCounted

## Converts the Markdown subset commonly returned by chat models into safe BBCode.
## Source BBCode is escaped before formatting tags are inserted.

const HEADING_SIZES := {
	1: 20,
	2: 18,
	3: 16,
}
const QUOTE_COLOR := "#58645C"
const RULE_COLOR := "#D8D3C8"
const CODE_BACKGROUND := "#E9E5DD"


static func to_bbcode(markdown: String) -> String:
	var lines := markdown.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	var output: Array[String] = []
	var code_lines: Array[String] = []
	var in_code_block := false

	for raw_line in lines:
		var line := str(raw_line)
		var trimmed := line.strip_edges()
		if trimmed.begins_with("```"):
			if in_code_block:
				output.append(_render_code_block(code_lines))
				code_lines.clear()
			in_code_block = not in_code_block
			continue
		if in_code_block:
			code_lines.append(line)
			continue

		if trimmed.is_empty():
			output.append("")
			continue

		var heading_level := _get_heading_level(trimmed)
		if heading_level > 0:
			var heading_text := trimmed.substr(heading_level).strip_edges()
			var heading_size: int = HEADING_SIZES.get(mini(heading_level, 3), 16)
			output.append(
				"[font_size=%d][b]%s[/b][/font_size]"
				% [heading_size, _inline_to_bbcode(heading_text)]
			)
			continue

		if trimmed.begins_with(">"):
			output.append(
				"[color=%s]%s[/color]"
				% [QUOTE_COLOR, _inline_to_bbcode(trimmed.substr(1).strip_edges())]
			)
			continue

		if trimmed == "---" or trimmed == "***" or trimmed == "___":
			output.append("[color=%s]────────────────[/color]" % RULE_COLOR)
			continue

		var unordered_item := _strip_unordered_list_marker(trimmed)
		if unordered_item != trimmed:
			output.append("• %s" % _inline_to_bbcode(unordered_item))
			continue

		var ordered_item := _split_ordered_list_item(trimmed)
		if not ordered_item.is_empty():
			output.append(
				"%s. %s"
				% [ordered_item.get("number", ""), _inline_to_bbcode(ordered_item.get("text", ""))]
			)
			continue

		output.append(_inline_to_bbcode(line))

	if in_code_block or not code_lines.is_empty():
		output.append(_render_code_block(code_lines))

	return "\n".join(output)


static func plain_text(markdown: String) -> String:
	var text := markdown.replace("\r\n", "\n").replace("\r", "\n")
	text = text.replace("```", "")
	for marker in ["**", "__", "~~", "`"]:
		text = text.replace(marker, "")
	var lines := text.split("\n")
	var output: Array[String] = []
	for raw_line in lines:
		var line := str(raw_line).strip_edges()
		var heading_level := _get_heading_level(line)
		if heading_level > 0:
			line = line.substr(heading_level).strip_edges()
		if line.begins_with(">"):
			line = line.substr(1).strip_edges()
		var unordered_item := _strip_unordered_list_marker(line)
		if unordered_item != line:
			line = unordered_item
		var ordered_item := _split_ordered_list_item(line)
		if not ordered_item.is_empty():
			line = str(ordered_item.get("text", ""))
		output.append(line)
	return "\n".join(output)


static func _inline_to_bbcode(text: String) -> String:
	var escaped := _escape_bbcode(text)
	escaped = _replace_links(escaped)
	escaped = _replace_marker(escaped, "**", "[b]", "[/b]")
	escaped = _replace_marker(escaped, "__", "[b]", "[/b]")
	escaped = _replace_marker(escaped, "~~", "[s]", "[/s]")
	escaped = _replace_marker(escaped, "`", "[code]", "[/code]")
	escaped = _replace_marker(escaped, "*", "[i]", "[/i]")
	return escaped


static func _replace_links(text: String) -> String:
	if not text.contains("[lb]") or not text.contains("[rb]("):
		return text
	var link_regex := RegEx.new()
	link_regex.compile("\\[lb\\]([^\\n]+?)\\[rb\\]\\((https?://[^\\s\\)]+)\\)")
	var matches := link_regex.search_all(text)
	for index in range(matches.size() - 1, -1, -1):
		var match := matches[index]
		var label := match.get_string(1)
		var url := match.get_string(2)
		var replacement := "[url=%s]%s[/url]" % [_escape_bbcode_attribute(url), label]
		text = (
			text.substr(0, match.get_start())
			+ replacement
			+ text.substr(match.get_end())
		)
	return text


static func _replace_marker(
	text: String,
	marker: String,
	open_tag: String,
	close_tag: String
) -> String:
	var parts := text.split(marker)
	if parts.size() < 3:
		return text
	var output := ""
	var marker_count := parts.size() - 1
	var paired_marker_count := marker_count if marker_count % 2 == 0 else marker_count - 1
	for index in range(parts.size()):
		output += str(parts[index])
		if index < parts.size() - 1:
			if index < paired_marker_count:
				output += open_tag if index % 2 == 0 else close_tag
			else:
				output += marker
	return output


static func _render_code_block(lines: Array[String]) -> String:
	var code := "\n".join(lines)
	return (
		"[bgcolor=%s][code]%s[/code][/bgcolor]"
		% [CODE_BACKGROUND, _escape_bbcode(code)]
	)


static func _get_heading_level(text: String) -> int:
	var level := 0
	while level < text.length() and level < 6 and text.substr(level, 1) == "#":
		level += 1
	if level == 0 or level >= text.length() or text.substr(level, 1) != " ":
		return 0
	return level


static func _strip_unordered_list_marker(text: String) -> String:
	for marker in ["- ", "* ", "+ "]:
		if text.begins_with(marker):
			return text.substr(marker.length()).strip_edges()
	return text


static func _split_ordered_list_item(text: String) -> Dictionary:
	var dot_index := text.find(". ")
	if dot_index <= 0 or dot_index > 4:
		return {}
	var prefix := text.substr(0, dot_index)
	if not prefix.is_valid_int():
		return {}
	return {
		"number": prefix,
		"text": text.substr(dot_index + 2).strip_edges(),
	}


static func _escape_bbcode(text: String) -> String:
	return (
		text
		.replace("[", "\uE000")
		.replace("]", "\uE001")
		.replace("\uE000", "[lb]")
		.replace("\uE001", "[rb]")
	)


static func _escape_bbcode_attribute(text: String) -> String:
	return text.replace("[", "").replace("]", "").replace("\"", "")
