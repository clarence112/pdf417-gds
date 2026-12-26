@tool
class_name PDF417_Util
extends RefCounted


static func sum(arr:PackedInt32Array) -> int:
	var s:int = 0
	for i in arr:
		s += i
	return s


static func from_base(digits:PackedInt32Array, base:int) -> int:
	#for k, v in enumerate(digits):
	#	v * (base ** (len(digits) - k - 1))

	var temp:PackedInt32Array = []
	for k in digits.size():
		var v := digits[k]
		temp.append(v * (base ** (len(digits) - k - 1)))

	return sum(temp)


static func to_base(value:int, base:int) -> PackedInt32Array:
	var digits:PackedInt32Array = []

	while value > 0:
		digits.insert(0, value % base)
		value = floori(value / base)

	return digits


static func switch_base(digits:PackedInt32Array, source_base:int, target_base:int) -> PackedInt32Array:
	return to_base(from_base(digits, source_base), target_base)


## Generator which chunks data into 6 bytes batches
static func chunks(data:PackedByteArray, size:int) -> Array[PackedByteArray]:
	var temp:Array[PackedByteArray] = []
	for i in range(0, data.size(), size):
		temp.append(data.slice(i, i + size))
	return temp


static func to_bytes(input:Variant, encoding := &"utf-8") -> PackedByteArray:
	if input is PackedByteArray:
		return PackedByteArray(input)

	if input is String:
		match encoding:
			&"utf-8", _:
				return input.to_utf8_buffer()

	assert(false, "Invalid input, expected string or bytes")
	return []
	#raise ValueError("Invalid input, expected string or bytes")
