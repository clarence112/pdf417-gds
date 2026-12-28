extends Node
#import pytest
#
#from pdf417.encoding import to_bytes
#from pdf417.compaction import (compact, compact_bytes, compact_numbers, compact_text, compact_text_interim)


static func test_byte_compactor():
	var do_compact = func(str:String):
		return PDF417_Compaction.compact_bytes(str.to_utf8_buffer())

	print(do_compact.call("alcool"))
	assert(do_compact.call("alcool") == [163, 238, 432, 766, 244])
	assert(do_compact.call("alcoolique") == [163, 238, 432, 766, 244, 105, 113, 117, 101])


static func test_text_compactor_interim():
	var do_compact = func(str:String):
		return PDF417_Compaction.compact_text_interim(str.to_utf8_buffer())

	# Upper transitions
	assert(do_compact.call("Ff") == [5, 27, 5])
	assert(do_compact.call("F#") == [5, 28, 15])
	assert(do_compact.call("F!") == [5, 28, 25, 10])

	# Lower transitions
	assert(do_compact.call("fF") == [27, 5, 28, 28, 5])
	assert(do_compact.call("f#") == [27, 5, 28, 15])
	assert(do_compact.call("f!") == [27, 5, 28, 25, 10])


# Bug where the letter g would be encoded as " in the PUNCT submode
# https://github.com/ihabunek/pdf417-py/issues/8
static func test_text_compactor_interim_error_letter_g():
	var do_compact = func(str:String):
		return PDF417_Compaction.compact_text_interim(str.to_utf8_buffer())

	assert(do_compact.call(">g") == [
		28,  # switch to MIXED
		25,  # switch to PUNCT
		2,   # Encode >"
		29,  # switch to UPPER
		27,  # switch to LOWER
		6,   # encode g
	])


static func test_text_compactor():
	var do_compact = func(str:String):
		return PDF417_Compaction.compact_text(str.to_utf8_buffer())

	assert(do_compact.call("Super ") == [567, 615, 137, 809])
	assert(do_compact.call("Super !") == [567, 615, 137, 808, 760])


static func test_numbers_compactor():
	var numbers:PackedByteArray = []
	for x in "01234":
		numbers.append(ord(x))
	assert(PDF417_Compaction.compact_numbers(numbers) == [112, 434])


static func test_compact():
	var do_compact = func(str:String):
		return PDF417_Compaction.compact(str.to_utf8_buffer())

	# When starting with text, the first code word does not need to be the switch
	assert(do_compact.call("ABC123") == [1, 88, 32, 119])

	# When starting with numbers, we do need to switch
	assert(do_compact.call("123ABC") == [902, 1, 223, 900, 1, 89])

	# Also with bytes
	assert(do_compact.call("\u000B") == [901, 11])

	# Alternate bytes switch code when number of bytes is divisble by 6
	assert(do_compact.call("\u000B\u000B\u000B\u000B\u000B\u000B") == [924, 18, 455, 694, 754, 291])


const VARIANTS = [
	[
		'7789777004000951 388044',
		[902, 30, 114, 386, 259, 234, 351, 900, 808, 98, 240, 124],
	],
	[
		'12345678901234 aaaaa 1111',
		[902, 171, 209, 269, 12, 434, 900, 807, 0, 0, 26, 841, 31, 59],
	],
	[
		"hello12345678901234world",
		[817, 131, 344, 902, 171, 209, 269, 12, 434, 900, 832, 437, 333],
	],
	[
		"hello123456789012world",
		[817, 131, 344, 841, 63, 125, 187, 249, 1, 87, 674, 521, 119],
	],
	[
		"12345678901234 109876543210123 123 123 123",
		[902, 171, 209, 269, 12, 434,
		 900, 809,
		 902, 1, 791, 564, 354, 522, 323,
		 900, 808, 32, 116, 32, 116, 32, 119]
	],
	[
		"\u000B3333\u000B3333",
		[901, 11, 900, 843, 93, 119, 901, 11, 900, 843, 93, 119]
	]
]


#@pytest.mark.parametrize("data,expected", VARIANTS)
static func test_numeric_compaction(data, expected):
	var do_compact = func(str):
		return PDF417_Compaction.compact(str.to_utf8_buffer(), true)

	assert(do_compact.call(data) == expected)


func _run() -> void:
	test_byte_compactor()
	test_text_compactor_interim()
	test_text_compactor_interim_error_letter_g()
	test_text_compactor()
	test_numbers_compactor()
	test_compact()

	for i in VARIANTS:
		test_numeric_compaction(i[0], i[1])


func _ready():
	_run()
