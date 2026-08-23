class_name SaveCodec
extends RefCounted

const ERROR_INVALID_DOCUMENT := "invalid_document"
const ERROR_ENCODE_FAILED := "encode_failed"
const ERROR_CORRUPT_JSON := "corrupt_json"


func encode(document: Variant) -> Dictionary:
	if typeof(document) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_DOCUMENT, "Save root must be a Dictionary")
	var json_text := JSON.stringify(document, "\t", false)
	if json_text.is_empty():
		return _failure(ERROR_ENCODE_FAILED, "JSON encoding produced no data")
	var verification := decode(json_text)
	if not bool(verification.get("success", false)):
		return _failure(ERROR_ENCODE_FAILED, String(verification.get("message", "")))
	return {
		"success": true,
		"error": "",
		"message": "",
		"json_text": json_text,
	}


func decode(json_text: String) -> Dictionary:
	if json_text.is_empty():
		return _failure(ERROR_CORRUPT_JSON, "Save JSON is empty")
	var parser := JSON.new()
	var parse_error := parser.parse(json_text)
	if parse_error != OK:
		return _failure(
			ERROR_CORRUPT_JSON,
			"JSON parse error at line %d: %s"
			% [parser.get_error_line(), parser.get_error_message()]
		)
	if typeof(parser.data) != TYPE_DICTIONARY:
		return _failure(ERROR_INVALID_DOCUMENT, "Save JSON root must be an object")
	return {
		"success": true,
		"error": "",
		"message": "",
		"data": (parser.data as Dictionary).duplicate(true),
	}


static func _failure(error_id: String, message: String) -> Dictionary:
	return {
		"success": false,
		"error": error_id,
		"message": message,
	}
