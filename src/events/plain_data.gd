class_name PlainData
## Dados simples: textos, números, booleanos, listas e dicionários, como os de um JSON.

## Até aqui, um decimal representa todo inteiro sem erro.
const _MAX_INTEGER := 9_007_199_254_740_992.0


static func is_plain(value: Variant) -> bool:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return true
		TYPE_ARRAY:
			return value.all(is_plain)
		TYPE_DICTIONARY:
			return value.keys().all(
				func(key: Variant) -> bool: return key is String and is_plain(value[key])
			)
	return false


## Os mesmos dados, com os números inteiros de volta: o JSON devolve todo número como decimal.
static func restore_integers(value: Variant) -> Variant:
	if value is float:
		return int(value) if value == floorf(value) and absf(value) < _MAX_INTEGER else value
	if value is not Array and value is not Dictionary:
		return value
	var copy: Variant = value.duplicate()
	for key: Variant in (value if value is Dictionary else range(value.size())):
		copy[key] = restore_integers(value[key])
	return copy


## Cópia que não pode ser alterada, inclusive nas listas e dicionários internos.
static func copy_read_only(value: Variant) -> Variant:
	if value is not Array and value is not Dictionary:
		return value
	var copy: Variant = value.duplicate()
	for key: Variant in (value if value is Dictionary else range(value.size())):
		copy[key] = copy_read_only(value[key])
	copy.make_read_only()
	return copy
