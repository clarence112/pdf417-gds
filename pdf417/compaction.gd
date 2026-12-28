@tool
class_name PDF417_Compaction
extends RefCounted

#from itertools import chain
#from pdf417.data import CHARACTERS_LOOKUP, SWITCH_CODES, Submode
#from pdf417.util import switch_base, to_base, chunks

# -- Number compaction mode ----------------------------------------------------
## Encodes data into code words using the Numbers compaction mode. [br]
## [br]
## Can encode: Digits 0-9, ASCII[br]
## Rate compaction: 2.9 bytes per code word
static func compact_numbers(data:PackedByteArray):
	var compact_chunk = func(chunk):
		var temp = []
		for x in chunk:
			temp.append(char(x))
		var number = "".join(temp)
		var value = int("1" + number)
		return PDF417_Util.to_base(value, 900)

	var compacted_chunks = []
	for chunk in PDF417_Util.chunks(data, 44):
		compacted_chunks.append_array(compact_chunk.call(chunk))

	return compacted_chunks


# -- Text compaction mode ------------------------------------------------------
static func compact_text_interim(data):
	var exists_in_submode = func(char, submode):
		return char in PDF417_Data.CHARACTERS_LOOKUP and submode in PDF417_Data.CHARACTERS_LOOKUP[char]

	var get_submode = func(char):
		if char not in PDF417_Data.CHARACTERS_LOOKUP:
			assert(false, "Cannot encode char: {}".format(char))
		var submodes = PDF417_Data.CHARACTERS_LOOKUP[char].keys()
		var preference = [PDF417_Data.Submode.LOWER, PDF417_Data.Submode.UPPER, PDF417_Data.Submode.MIXED, PDF417_Data.Submode.PUNCT]
		for submode in preference:
			if submode in submodes:
				return submode

		assert(false, "Cannot encode char: {}".format(char))

	# By default, encoding starts with uppercase submode
	var submode = PDF417_Data.Submode.UPPER
	var codes := []
	for char in data:
		# Do we need to switch submode?
		# TODO: use one-character switches
		if not exists_in_submode.call(char, submode):
			var prev_submode = submode
			submode = get_submode.call(char)
			var switch_codes = PDF417_Data.SWITCH_CODES[prev_submode][submode]
			codes.append_array(switch_codes)
		codes.append(PDF417_Data.CHARACTERS_LOOKUP[char][submode])
	return codes

## Encodes data into code words using the Text compaction mode.[br]
## [br]
## Can encode: ASCII 9, 10, 13 and 32-126[br]
## Rate compaction: 2 bytes per code word
static func compact_text(data):
	# Since each code word consists of 2 characters, a padding value is
	# needed when encoding a single character. 29 is used as padding because
	# it's a switch in all 4 submodes, and doesn't add any data.
	const PADDING_INTERIM_CODE = 29

	var compact_chunk = func(chunk):
		if len(chunk) == 1:
			chunk.append(PADDING_INTERIM_CODE)
		return 30 * chunk[0] + chunk[1]

	var interim_codes = compact_text_interim(data)
	var temp = []
	for chunk in PDF417_Util.chunks(interim_codes, 2):
		temp.append(compact_chunk.call(chunk))
	return temp


# -- Bytes compaction mode -----------------------------------------------------
## Encodes data into code words using the Byte compaction mode.[br]
## [br]
## Can encode: ASCII 0 to 255[br]
## Rate compaction: 1.2 byte per code word
static func compact_bytes(data):
	#Encodes a chunk consisting of exactly 6 bytes.
	#
	#The chunk is encoded to 5 code words by changing
	#the base from 256 to 900.
	var compact_full_chunk = func(chunk):
		var digits = []
		for i in chunk:
			digits.append(i)
		return PDF417_Util.switch_base(digits, 256, 900)

	var compact_incomplete_chunk = func(chunk):
		#Encodes a chunk consisting of less than 6 bytes.
		#
		#The chunk is encoded to 6 code words leaving the base unchanged.
		var out = []
		for i in chunk:
			out.append(i)
		return out

	var compact_chunk = func(chunk):
		return compact_full_chunk.call(chunk) if len(chunk) == 6 else compact_incomplete_chunk.call(chunk)

	var compacted_chunks = []
	for chunk in PDF417_Util.chunks(data, 6):
		compacted_chunks.append_array(compact_chunk.call(chunk))
	#compacted_chunks = [compact_chunk(chunk) for chunk in chunks(data, size=6)]

	return compacted_chunks


# -- Bringing it all together --------------------------------------------------

## Encodes given data into an array of PDF417 code words.
static func compact(data, numeric_compaction := true):
	var compact_chunk = func(ordinal, chunk, compact_fn):
		var code_words = []
		# Add the switch code if required
		var add_switch_code = (ordinal > 0) or (compact_fn != compact_text)
		if add_switch_code:
			code_words.append(get_switch_code(compact_fn, chunk))
		code_words.extend(compact_fn.call(chunk))
		return code_words

	var compact_chunks = func(chunks):
		var compacted_chunks = []
		for ordinal in chunks.size():
			var args = chunks[ordinal]
			compacted_chunks.append_array(compact_chunk.call(ordinal, args[0], args[1]))
		return compacted_chunks

	var split_to_chunks = func(data:String):
		#Splits a string into chunks which can be encoded with the
		#same encoder.

		#Implemented as a generator which yields chunks and
		#the appropriate encoder.

		#TODO: Currently always switches to the best encoder, even if it's just
		#for one character, consider a better algorithm.

		# Default compaction mode is Text
		# (does not require an initial switch code)
		var function := compact_text
		var chunk = []

		var outp = []
		for char in data:
			var new_function := get_optimal_compactor_fn(ord(char))
			if function != new_function:
				if chunk:
					outp.append([chunk, function])

				chunk = []
				function = new_function
			chunk.append(ord(char))

		if chunk:
			outp.append([chunk, function])

	var compact_equals = func(chunks):
		var outp = []
		var prev_chunk = []
		var prev_fn = null

		for i in chunks:
			var chunk = i[0]
			var fn:Callable = i[1]
			if prev_chunk != []:
				prev_chunk = chunk
				prev_fn = fn
				continue

			if prev_fn == fn:
				prev_chunk.extend(chunk)
				continue

			outp.append([prev_chunk, prev_fn])
			prev_chunk = chunk
			prev_fn = fn

		if prev_chunk:
			outp.append([prev_chunk, prev_fn])
		return outp

	var replace_short_numbers = func(chunks):
		var prev_chunk = []
		var prev_fn = null

		var outp = []
		for i in chunks:
			var chunk = i[0]
			var fn = i[1]
			if prev_chunk == []:
				prev_chunk= chunk
				prev_fn = fn
				continue

			if len(chunk) < 13 and fn == compact_numbers:
				if prev_fn == compact_text:
					outp.append([prev_chunk + chunk, prev_fn])
					prev_chunk = []
					prev_fn = null
				else:
					outp.append([prev_chunk, prev_fn])
					prev_chunk = chunk
					prev_fn = compact_text
			else:
				outp.append([prev_chunk, prev_fn])
				prev_chunk = chunk
				prev_fn = fn

		if prev_chunk:
			outp.append([prev_chunk, prev_fn])
		return outp

	var chunks = split_to_chunks.call(data)
	if numeric_compaction:
		chunks = compact_equals.call(replace_short_numbers.call(chunks))

	return compact_chunks.call(chunks)


static func get_optimal_compactor_fn(char:int) -> Callable:
	if (48 <= char) and (char <= 57):
		return compact_numbers

	if char in PDF417_Data.CHARACTERS_LOOKUP:
		return compact_text

	return compact_bytes


static func get_switch_code(compact_fn, data):
	const TEXT = 900
	const BYTES = 901
	const BYTES_ALT = 924
	const NUMBERS = 902

	if compact_fn == compact_text:
		return TEXT

	if compact_fn == compact_bytes:
		return BYTES_ALT if len(data) % 6 == 0 else BYTES

	if compact_fn == compact_numbers:
		return NUMBERS

	assert(false, "Nonexistant compaction function")
