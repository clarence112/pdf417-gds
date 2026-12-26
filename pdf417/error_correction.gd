@tool
class_name PDF417_ErrorCorrection
extends RefCounted

#from builtins import range
#from pdf417.data import ERROR_CORRECTION_FACTORS


static func compute_error_correction_code_words(data_words:PackedInt32Array, level:int) -> PackedInt32Array:
	assert((0 <= level) and (level <= 8))

	# Correction factors for the given level
	var factors:PackedInt32Array = PDF417_Data.ERROR_CORRECTION_FACTORS[level]

	# Number of EC words
	var count := 2 ** (level + 1)

	# Correction code words list, prepopulated with zeros
	var ec_words:PackedInt32Array = []
	ec_words.resize(count)

	# Do the math
	for data_word in data_words:
		var temp := (data_word + ec_words[-1]) % 929

		for x in range(count - 1, -1, -1):
			var word := ec_words[x - 1] if x > 0 else 0
			ec_words[x] = (word + 929 - (temp * factors[x]) % 929) % 929

	ec_words.reverse()
	var final:PackedInt32Array = []
	for x in ec_words:
		if x > 0:
			final.append(929 - x)
		else:
			final.append(x)

	return final

	#return [929 - x if x > 0 else x for x in reversed(ec_words)]
