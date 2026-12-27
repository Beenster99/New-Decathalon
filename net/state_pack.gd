class_name StatePack
extends RefCounted
## Packs an athlete's state small, because it goes to seven others twenty times a second. Holds bools, ints, floats, short
## strings, Vector2 and Vector3 under short names. Floats keep about seven digits.

const LIMIT := 200     ## bytes


## Returns an empty array when the state is too big or holds anything else.
static func pack(state: Dictionary) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	for key: Variant in state:
		var name_of := str(key).to_utf8_buffer()
		var value: Variant = state[key]
		if name_of.size() > 24:
			push_error("StatePack: the name %s is too long" % key)
			return PackedByteArray()
		out.put_u8(name_of.size())
		out.put_data(name_of)
		out.put_u8(TYPE_STRING if value is StringName else typeof(value))
		match typeof(value):
			TYPE_BOOL:
				out.put_u8(int(value))
			TYPE_INT:
				out.put_32(value)
			TYPE_FLOAT:
				out.put_float(value)
			TYPE_STRING, TYPE_STRING_NAME:
				var text := str(value).to_utf8_buffer().slice(0, 40)
				out.put_u8(text.size())
				out.put_data(text)
			TYPE_VECTOR2, TYPE_VECTOR3:
				for i in 2 if value is Vector2 else 3:
					out.put_float(value[i])
			_:
				push_error("StatePack: %s can't be sent" % key)
				return PackedByteArray()
	if out.get_size() > LIMIT:
		push_error("StatePack: %d bytes, and %d is the most" % [out.get_size(), LIMIT])
		return PackedByteArray()
	return out.data_array


## Returns null for anything damaged.
static func unpack(bytes: PackedByteArray) -> Variant:
	var out := {}
	var at := 0
	while at < bytes.size():
		var length := bytes[at]
		if at + length + 2 > bytes.size():
			return null
		var key := bytes.slice(at + 1, at + 1 + length).get_string_from_utf8()
		var kind := bytes[at + 1 + length]
		at += length + 2
		var size: int = {TYPE_BOOL: 1, TYPE_INT: 4, TYPE_FLOAT: 4, TYPE_STRING: 1, TYPE_VECTOR2: 8, TYPE_VECTOR3: 12}.get(kind, 1000)
		if at + size > bytes.size():
			return null
		match kind:
			TYPE_BOOL:
				out[key] = bytes[at] != 0
			TYPE_INT:
				out[key] = bytes.decode_s32(at)
			TYPE_STRING:
				size += bytes[at]
				if at + size > bytes.size():
					return null
				out[key] = bytes.slice(at + 1, at + size).get_string_from_utf8()
			_:
				var parts: Array[float] = []
				for i in size / 4:
					parts.append(bytes.decode_float(at + i * 4))
					if not is_finite(parts[i]):
						return null
				out[key] = parts[0] if kind == TYPE_FLOAT else Vector2(parts[0], parts[1]) if kind == TYPE_VECTOR2 \
					else Vector3(parts[0], parts[1], parts[2])
		at += size
	return out
