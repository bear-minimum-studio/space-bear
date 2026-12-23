class_name CiviliansRecord

## The most civilians saved in a run, kept from one session to the next

const PATH = "user://records.cfg"
const SECTION = "civilians"
const KEY = "most_saved"

static func best(path := PATH) -> int:
	var file = ConfigFile.new()
	# No file yet: no run was finished
	if file.load(path) != OK:
		return 0
	return file.get_value(SECTION, KEY, 0)

## Only kept if it beats the best one
static func submit(saved: int, path := PATH):
	if saved <= best(path):
		return
	var file = ConfigFile.new()
	file.load(path)
	file.set_value(SECTION, KEY, saved)
	file.save(path)
