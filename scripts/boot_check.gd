extends Node3D

## Test feed. Runs for the whole session and reports through the chat-style DebugFeed bubbles:
##   - compile errors in any script in res://scripts (checked once at start)
##   - startup problems (world never built the title screen, loading screen stuck)
##   - game events while you play: run start and end, cash, demolished houses, bank heists, jobs
## Remove this node from scenes/main.tscn once testing is finished.

const SCRIPT_DIR := "res://scripts"
const VERSION := "0.11.25"
const TITLE_CHECK_AT := 3.0
const BEAT := 1.0
const LOADING_STUCK := 20.0

var _feed: DebugFeed = null
var _elapsed := 0.0
var _beat_t := 0.0
var _title_checked := false
var _title_bad := false
var _loading_t := 0.0
var _loading_warned := false

var _was_run := false
var _last_money := 0
var _last_gone := 0
var _last_bank := 0
var _last_job := ""


func _ready() -> void:
	_feed = DebugFeed.new()
	add_child(_feed)
	var problems := _compile_all()
	if problems.is_empty():
		DebugFeed.say("Boot OK · Protocol %s" % VERSION)
	else:
		for p in problems:
			DebugFeed.error("Compile failed: %s\n%s" % [p, _detail(p)])


## Extra facts for a failing script: is the file in the build, does it load, and the reload error code.
func _detail(file: String) -> String:
	var path := "%s/%s" % [SCRIPT_DIR, file]
	var in_pck := FileAccess.file_exists(path)
	var src := FileAccess.get_file_as_string(path)
	var s = load(path)
	var info := "in_build=%s src_chars=%d load=%s" % [str(in_pck), src.length(), "null" if s == null else "ok"]
	if s != null and s is GDScript:
		info += " reload_err=%d" % s.reload()
	return info


func _compile_all() -> Array:
	var bad: Array = []
	for n in DirAccess.get_files_at(SCRIPT_DIR):
		var file: String = n.trim_suffix(".remap")
		if not file.ends_with(".gd"):
			continue
		var s = load("%s/%s" % [SCRIPT_DIR, file])
		if s == null or not (s is GDScript) or not s.can_instantiate():
			bad.append(file)
	return bad


func _process(delta: float) -> void:
	_elapsed += delta
	var world := get_node_or_null("World")
	if world == null:
		return

	if not _title_checked and _elapsed >= TITLE_CHECK_AT:
		_title_checked = true
		if world.get("_title") == null:
			_title_bad = true
			DebugFeed.error("Title screen was never built. world.gd _ready() stopped early. Check the scripts it calls.")

	var loading = world.get("_loading")
	if loading != null and loading.visible:
		_loading_t += delta
		if _loading_t > LOADING_STUCK and not _loading_warned:
			_loading_warned = true
			DebugFeed.warn("Loading screen has been up for over %d seconds" % int(LOADING_STUCK))
	else:
		_loading_t = 0.0
		_loading_warned = false

	_beat_t += delta
	if _beat_t < BEAT:
		return
	_beat_t = 0.0
	_events(world)


func _events(world) -> void:
	var run: bool = world.in_run()
	if run and not _was_run:
		DebugFeed.say("Run started")
		_last_money = world.money
		_last_gone = world._gone.size()
		_last_bank = world.bank_done.size()
	elif not run and _was_run:
		DebugFeed.say("Run ended")
	_was_run = run
	if not run:
		return

	var money: int = world.money
	if money > _last_money:
		DebugFeed.say("+$%d  (cash $%d)" % [money - _last_money, money])
	_last_money = money

	var gone: int = world._gone.size()
	if gone > _last_gone:
		DebugFeed.say("House demolished (%d total)" % gone)
	_last_gone = gone

	var bank: int = world.bank_done.size()
	if bank > _last_bank:
		DebugFeed.say("Bank robbed")
	_last_bank = bank

	var job := ""
	if world.missions != null and not world.missions.current.is_empty():
		job = str(world.missions.current.get("type", "job"))
	if job != _last_job:
		if job != "":
			DebugFeed.say("Job started: %s" % job)
		elif _last_job != "":
			DebugFeed.say("Job over: %s" % _last_job)
	_last_job = job
