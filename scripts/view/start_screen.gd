extends Control
## The first thing the player sees: carry on with a saved game, start a run of Survival
## on random land, or choose a scenario. Started with --seed or --sea, it goes straight
## into a game, as tools and quick tests expect.

const Colony := preload("res://scripts/sim/colony.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Place := preload("res://scripts/sim/place.gd")
const Saves := preload("res://scripts/view/saves.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const WIDTH := 520.0
const GAME := "res://scenes/main.tscn"
## The scenarios there are, with what to say of each.
const SCENARIOS := [
	{
		"name": "Jamestown: The First Winter",
		"about": "A hundred men on a marshy island far up the James, among the Paspahegh, with half a fort. Get enough of them through to the spring of 1608. The land is as it was, and so is the drought, the worst in centuries.",
		"place": "jamestown",
	},
]
## What a run's qualities are called.
const QUALITIES := {
	"no river": "No river runs up into the country.",
	"more settlers": "More settlers than usual.", "less settlers": "Fewer settlers than usual.",
	"more food": "Well provisioned.", "less food": "Short of provisions.",
	"more tools": "More tools than usual.", "less tools": "Short of tools.",
	"more copper": "More copper to trade.", "less copper": "Little copper to trade.",
}
const SEAS := {
	"[0]": "The sea to the east.", "[1]": "The sea to the south.", "[2]": "The sea to the west.", "[3]": "The sea to the north.",
	"[0, 1]": "A cape, with the sea to the east and south.", "[3, 2]": "A cape, with the sea to the north and west.",
	"[1, 2, 3]": "A neck of land, with the sea on three sides.",
}

## How the neighbors can be in Survival, and what that means.
const TEMPERS := {Place.Temper.FRIENDLY: "Friendly", Place.Temper.AGGRESSIVE: "Aggressive"}
const ABOUT_TEMPERS := {
	Place.Temper.FRIENDLY: "They mean you no harm, and will trade once you find them. The more you grow, the less they like it. Then they raid, with more men each time.",
	Place.Temper.AGGRESSIVE: "They want you gone. Expect a few within weeks, and more each time. Peace can be made, and will need keeping.",
}

static var temper := Place.Temper.FRIENDLY  ## What was chosen last.

var tempers: Dictionary[int, Button] = {}
var _about: Label
var _page: VBoxContainer
var _run_seed := 0


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seed=") or argument.begins_with("--sea="):
			_launch.call_deferred(func(game: Node) -> void: pass)
			return
	theme = Widgets.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.11, 0.09, 0.07)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var panel := PanelContainer.new()
	middle.add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = WIDTH
	_page.add_theme_constant_override("separation", 12)
	margin.add_child(_page)
	_show_title()


func _clear() -> void:
	for child in _page.get_children():
		child.queue_free()


func _say(text: String) -> Label:
	var line := Widgets.paragraph(WIDTH)
	line.text = text
	_page.add_child(line)
	return line


func _button(text: String, action: Callable) -> Button:
	var button := Widgets.button(text)
	button.custom_minimum_size = Vector2(WIDTH, 44)
	button.pressed.connect(action)
	_page.add_child(button)
	return button


func _show_title() -> void:
	_clear()
	var title := Widgets.title("Venture Lord")
	title.add_theme_font_size_override("font_size", 36)
	_page.add_child(title)
	_say("Govern an English colony in Virginia, and keep it alive.")
	for slot: String in [Saves.SAVED, Saves.AUTO]:
		var about := Saves.describe(slot)
		if not about.is_empty() and about["fits"]:
			var words := "Carry on: %s" % about["text"] if slot == Saves.SAVED else "Carry on from the start of the month: %s" % about["text"]
			_button(words, func() -> void: _launch(func(game: Node) -> void: game.saved = Saves.read(slot)))
	_button("Survival", _show_survival.bind(randi()))
	_button("Scenarios", _show_scenarios)
	_button("Quit", func() -> void: get_tree().quit())


## A run of Survival, rolled from a seed, with what makes it different.
func _show_survival(seed_value: int) -> void:
	_run_seed = seed_value & 0x7fffffff
	var place: Place = Place.survival(_run_seed)
	_clear()
	_page.add_child(Widgets.title("Survival"))
	_say("Random land, and a colony that may start with more or less than usual.")
	_page.add_child(Widgets.section("This run"))
	_say(SEAS.get(str(place.sea), "The sea on %d sides." % place.sea.size()))
	var qualities := place.qualities.filter(func(each: String) -> bool: return not each.ends_with(" tools"))  # Nobody needs any there.
	if qualities.is_empty():
		_say("Settlers, provisions and copper as usual.")
	for quality: String in qualities:
		_say(QUALITIES.get(quality, quality))
	if W.ON:
		_add_tempers()
	# The seed, to share a run or play one again.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_page.add_child(row)
	var called := Widgets.label("Seed")
	Widgets.tint(called, Widgets.INK_FADED)
	row.add_child(called)
	var typed := LineEdit.new()
	typed.text = str(_run_seed)
	typed.custom_minimum_size.x = 200
	typed.text_submitted.connect(func(text: String) -> void: _show_survival(text.to_int()))
	row.add_child(typed)
	var use := Widgets.button("Use this seed")
	use.pressed.connect(func() -> void: _show_survival(typed.text.to_int()))
	row.add_child(use)
	_button("Begin", func() -> void:
		_launch(func(game: Node) -> void:
			game.place = WarWords.allow(Place.survival(_run_seed))
			game.place.temper = temper
			game.place.picks_work = true
			game.game_seed = _run_seed
			game.opening = true
		)
	)
	_button("Roll again", func() -> void: _show_survival(randi()))
	_button("Back", _show_title)


func _add_tempers() -> void:
	_page.add_child(Widgets.section("The neighbors"))
	tempers = Widgets.choices(_page, TEMPERS, _choose_temper)
	_about = _say("")
	_about.custom_minimum_size.y = 44
	_choose_temper(temper)


func _choose_temper(wanted: int) -> void:
	temper = wanted as Place.Temper
	for each in tempers:
		tempers[each].set_pressed_no_signal(each == temper)
	_about.text = ABOUT_TEMPERS[temper]


func _show_scenarios() -> void:
	_clear()
	_page.add_child(Widgets.title("Scenarios"))
	for scenario: Dictionary in SCENARIOS:
		_page.add_child(Widgets.section(scenario["name"]))
		_say(scenario["about"])
		_button("Begin", func() -> void:
			_launch(func(game: Node) -> void:
				game.place = WarWords.allow(Place.jamestown())
				game.place.picks_work = true
				game.opening = true
			)
		)
	_button("Back", _show_title)


## Puts the game in place of this screen, set up by `prepare`.
func _launch(prepare: Callable) -> void:
	var tree := get_tree()
	var game: Node = (load(GAME) as PackedScene).instantiate()
	prepare.call(game)
	tree.root.add_child.call_deferred(game)
	tree.set_deferred("current_scene", game)
	get_parent().remove_child.call_deferred(self)
	queue_free()
