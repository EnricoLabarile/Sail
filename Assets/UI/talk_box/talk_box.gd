extends Control
## THE TALK BOX: a speech bubble in the world, over the head of whoever is talking (Enrico, Dec 2026: like
## A Short Hike). Assets/NPCs/npc/npc.gd opens it. (In Unreal: a UMG widget in screen space that follows an actor,
## with a little typewriter logic.)
##
## How it looks: a rounded paper bubble with an ink border, a tail pointing down at the speaker, the speaker's name
## on a little ink tab at its top left, the words inside. It pops open with a bounce, sits over the speaker's head
## every frame (where the boat's camera sees it), and is kept inside the screen. The bubble is as wide as the
## page's words need (up to `max_text_width`), so a short line makes a small bubble.
## Each page is typed out letter by letter (`letters_per_second`), with a blip every few letters. Once a page is all
## there, a little ink triangle bobs in the bottom right corner: tap for more.
## A tap on the interaction button (Assets/UI/interaction_button calls `tap`):
##   - while the page is still being typed: the whole page shows at once;
##   - once it's all there: the next page (the bubble resizes with a small pop); after the last page it closes.
## While it's open the anchor can't be worked (boat.gd `talking`), and everything in the group
## "hidden_while_talking" is hidden (the wind vane and the hearts, Enrico).
##
## NOT dithered (Enrico): the TalkBox CanvasLayer (115) stays outside the game view (game_view.gd doesn't move it),
## so the bubble and its words are drawn crisp at the phone's full resolution, over the dithered world.
## The portrait an NPC passes is not shown any more (A Short Hike's bubbles have none).

@export var letters_per_second := 30.0    # how fast the words are typed out (higher = quicker)
@export var letters_per_blip := 2          # a talk blip (Sfx.talk_blip, Animal Crossing style) every this many letters

@export_group("Bubble")
@export var max_text_width := 220.0        # the widest a line of words gets, in screen points (the screen is 360)
@export var font_size := 13                # the words' size
@export var name_font_size := 11           # the name tab's size
@export var padding := Vector2(12, 10)     # room between the bubble's edge and the words
@export var corner_radius := 10.0          # how round the bubble's corners are
@export var border_width := 2.0            # the ink line round it
@export var tail_height := 14.0            # how far the tail reaches down from the bubble to the speaker's head
@export var tail_width := 16.0             # how wide the tail is where it leaves the bubble
@export var screen_margin := 8.0           # the bubble never goes closer than this to the screen's edges
@export var pop_time := 0.28               # seconds for the bounce when it opens
@export var page_pop := 0.92               # a new page starts at this size and bounces back to full
@export var close_time := 0.12             # seconds to shrink away when the talk is over
@export var more_bob_speed := 3.0          # bobs a second of the "more" triangle
@export_group("")

const PAPER := Color("ebe7dc")
const INK := Color("1b1a17")

signal finished                            # the last page was closed

var pages: Array[String] = []              # the lines being shown, one entry a page
var page := 0                              # which page is showing now
var letters_shown := 0.0                   # how many letters of this page are typed out so far
var letters_since_blip := 0                # letters typed since the last blip
var on_finished: Callable                  # who to tell when it's over (the NPC)
var speaker: Node3D                        # who is talking: the bubble sits over this node...
var head_height := 3.5                     # ...this many metres above its pivot (npc.gd `bubble_height`)
var tail_tip := Vector2.ZERO               # where the tail points, in the bubble's own coordinates
var show_tail := true                      # false when the speaker is off the screen (the bubble then waits at the top)
var time := 0.0                            # for the "more" triangle's bob
var open_now := false                      # a talk is going on (the bubble may still be shrinking after it's over)
var pop_tween: Tween                       # the bounce (opening, new page, closing)
var bubble_style: StyleBoxFlat             # the rounded paper rectangle with its ink border

@onready var name_label: Label = $Name
@onready var text_label: Label = $Text


func _ready() -> void:
	add_to_group("talk_box")               # so an NPC finds it (npc.gd)
	visible = false
	set_process(false)                     # it runs only while the bubble shows (open / _close)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The bubble's look, made once: paper, an ink border, round corners (like a StyleBox in a UMG Border).
	bubble_style = StyleBoxFlat.new()
	bubble_style.bg_color = PAPER
	bubble_style.border_color = INK
	bubble_style.set_border_width_all(int(border_width))
	bubble_style.set_corner_radius_all(int(corner_radius))
	bubble_style.anti_aliasing = false     # crisp edges, as the rest of the 1-bit look
	# The words' and the name's look.
	text_label.add_theme_font_size_override("font_size", font_size)
	text_label.add_theme_color_override("font_color", INK)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", name_font_size)
	name_label.add_theme_color_override("font_color", PAPER)


func _process(dt: float) -> void:
	time += dt
	_follow_speaker()
	queue_redraw()                         # the tail follows the speaker and the "more" triangle bobs
	if not open_now:
		return
	# The typewriter: a few more letters every frame, until the whole page is there.
	var total := text_label.get_total_character_count()
	if letters_shown < total:
		var before := int(letters_shown)
		letters_shown = minf(total, letters_shown + letters_per_second * dt)
		text_label.visible_characters = int(letters_shown)
		# The voice: count the new letters (spaces and punctuation are silent) and blip every letters_per_blip.
		for i in range(before, int(letters_shown)):
			if i < text_label.text.length() and _is_spoken(text_label.text[i]):
				letters_since_blip += 1
				if letters_since_blip >= letters_per_blip:
					letters_since_blip = 0
					Sfx.talk_blip()


## Opens the bubble with these pages (an NPC calls it). `when_done` is called after the last page is closed.
## `who` is the node the bubble sits over, `height` how many metres above it (its head). `picture` (a portrait) is
## accepted but not shown: the bubble has no room for it (A Short Hike style).
func open(speaker_name: String, _picture: Texture2D, lines: Array[String], when_done: Callable,
		who: Node3D = null, height := 3.5) -> void:
	if lines.is_empty():
		push_warning("talk_box.gd: open() was given no lines, nothing to say")
		return
	pages = lines
	page = 0
	on_finished = when_done
	speaker = who
	head_height = height
	name_label.text = speaker_name
	name_label.visible = speaker_name != ""
	open_now = true
	_set_boat_talking(true)
	_show_hud(false)
	visible = true
	set_process(true)                      # the typewriter and the following, every frame while it shows
	_show_page()
	_pop(0.0, pop_time)                    # from nothing, with a bounce


## A tap on the interaction button: finish typing this page, or go on to the next, or close after the last.
func tap() -> void:
	if not open_now:
		return
	if letters_shown < text_label.get_total_character_count():
		letters_shown = text_label.get_total_character_count()      # show the whole page at once
		text_label.visible_characters = -1                          # -1 = every letter
		return
	page += 1
	if page < pages.size():
		_show_page()
		_pop(page_pop, pop_time * 0.6)     # a small bounce: something new to read
	else:
		_close()


## Puts this page's words in and makes the bubble the size they need.
func _show_page() -> void:
	text_label.text = pages[page]
	letters_shown = 0.0
	text_label.visible_characters = 0
	letters_since_blip = letters_per_blip - 1   # so the first letter of a page blips at once
	_fit_to_words()


## The bubble's size: as wide as the page's longest line (never wider than max_text_width, longer lines wrap onto
## the next one), as tall as its lines. Worked out for the whole page at once, so the bubble doesn't grow while the
## letters are typed. Then the name tab on top and the words inside are put in their places.
func _fit_to_words() -> void:
	var font := text_label.get_theme_font("font")
	# The same line breaks the label uses (AUTOWRAP_WORD_SMART): at new lines, between words, and inside a word
	# only if it's too long for a line on its own.
	var breaks := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var words_size := font.get_multiline_string_size(text_label.text, HORIZONTAL_ALIGNMENT_LEFT,
			max_text_width, font_size, -1, breaks)
	var width := minf(ceilf(words_size.x) + 2.0, max_text_width)
	# How many lines that made (each is one font height tall), and the label's own gap between lines.
	var line_count := maxi(1, roundi(words_size.y / font.get_height(font_size)))
	var line_gap := text_label.get_theme_constant("line_spacing")
	var height := ceilf(words_size.y) + (line_count - 1) * line_gap
	text_label.position = padding
	text_label.size = Vector2(width, height)
	# The name tab must fit on top too.
	var name_width := 0.0
	if name_label.visible:
		name_width = name_label.get_theme_font("font").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, name_font_size).x
	size = Vector2(maxf(width, name_width + 16.0) + padding.x * 2.0, height + padding.y * 2.0).ceil()
	# The name sits on a little ink tab straddling the bubble's top edge, near its left corner.
	name_label.size = Vector2(name_width, 0)
	name_label.position = Vector2(padding.x + 2.0, -name_label.get_combined_minimum_size().y * 0.6).round()
	_follow_speaker()


## Every frame: the bubble over the speaker's head on the screen (the tail's tip just above it), kept inside the
## screen. The boat's camera draws into the game view (a smaller picture, game_view.gd), so its point is turned into a
## share of that picture (0..1) and then into the same share of the screen, as the floating shop's bubble does.
func _follow_speaker() -> void:
	var screen := get_viewport().get_visible_rect().size
	var tip := Vector2(screen.x * 0.5, 0.0)
	show_tail = false
	var boat := Boat.current
	if speaker != null and is_instance_valid(speaker) and boat != null and boat.camera != null:
		var head := speaker.global_position + Vector3(0, head_height, 0)
		if not boat.camera.is_position_behind(head):
			var in_view := boat.camera.unproject_position(head)
			tip = in_view / boat.camera.get_viewport().get_visible_rect().size * screen
			show_tail = true
	var top_room := screen_margin + 12.0   # room for the name tab above the bubble
	var place := Vector2(tip.x - size.x * 0.5, tip.y - tail_height - size.y)
	place.x = clampf(place.x, screen_margin, screen.x - size.x - screen_margin)
	place.y = clampf(place.y, top_room, screen.y - size.y - screen_margin)
	position = place.round()
	tail_tip = tip - position
	# The tail only makes sense if the head is below the bubble (pushed to the top of the screen, it would point up).
	if tail_tip.y < size.y + 2.0:
		show_tail = false
	# The bounce grows out of the tail's root (or the bubble's bottom middle without a tail).
	pivot_offset = Vector2(_tail_root_x(), size.y)


## Where the tail leaves the bubble's bottom edge: under the speaker, but never on a round corner.
func _tail_root_x() -> float:
	var side := corner_radius + tail_width * 0.5 + 2.0
	if not show_tail:
		return size.x * 0.5
	return clampf(tail_tip.x, side, size.x - side)


## The bounce: the bubble scales from `from` to full size, overshooting a little (Tween with TRANS_BACK; like a
## Timeline with an overshooting curve in Unreal). The words and the name, its children, scale with it.
func _pop(from: float, seconds: float) -> void:
	if pop_tween:
		pop_tween.kill()
	scale = Vector2.ONE * from
	pop_tween = create_tween()
	pop_tween.tween_property(self, "scale", Vector2.ONE, seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Is this letter "said"? Letters and numbers are; spaces and punctuation make no sound.
func _is_spoken(letter: String) -> bool:
	return letter.to_lower() != letter.to_upper() or letter.is_valid_int()


## The talk is over: the game goes on at once (the NPC is told, the boat can sail), and the bubble shrinks away.
func _close() -> void:
	open_now = false
	_set_boat_talking(false)
	_show_hud(true)
	finished.emit()
	if on_finished.is_valid():
		on_finished.call()
	if open_now:
		return                             # the NPC opened a new talk straight away: keep showing it
	if pop_tween:
		pop_tween.kill()
	pop_tween = create_tween()
	pop_tween.tween_property(self, "scale", Vector2.ZERO, close_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pop_tween.tween_callback(_hide_bubble)


func _hide_bubble() -> void:
	visible = false
	set_process(false)
	speaker = null


## Hides (or shows again) every node in the group "hidden_while_talking": the wind vane and the hearts.
## (Through the Hud autoload, Assets/UI/hud.gd: at the end of a talk they come back only if nothing else still
## hides them.)
func _show_hud(show: bool) -> void:
	Hud.set_hidden("talk", ["hidden_while_talking"], not show)


## The boat ignores the anchor while someone is talking (boat.gd toggle_anchor).
func _set_boat_talking(on: bool) -> void:
	var boat := Boat.current
	if boat:
		boat.talking = on


## The bubble: the rounded paper rectangle, the tail down to the speaker, the name tab, and the "more" triangle.
func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(bubble_style, rect)
	if show_tail:
		_draw_tail()
	if name_label.visible:
		var tab := Rect2(name_label.position - Vector2(5, 1),
				Vector2(name_label.size.x + 10.0, name_label.get_combined_minimum_size().y + 2.0))
		draw_rect(tab, INK)
	if open_now and letters_shown >= text_label.get_total_character_count():
		_draw_more()


## The tail: a paper triangle from the bubble's bottom edge to the speaker's head, its two sides in ink. It's painted
## over the bubble's border where it leaves it, so the bubble and the tail are one shape.
func _draw_tail() -> void:
	var root_x := _tail_root_x()
	var left := Vector2(root_x - tail_width * 0.5, size.y - border_width - 0.5)
	var right := Vector2(root_x + tail_width * 0.5, size.y - border_width - 0.5)
	# The tip: under the speaker, but leaning at most a tail's width sideways (if the bubble was pushed aside by
	# the screen's edge the tail would get long and thin otherwise).
	var tip := Vector2(clampf(tail_tip.x, root_x - tail_width, root_x + tail_width), size.y + tail_height)
	draw_colored_polygon(PackedVector2Array([left, right, tip]), PAPER)
	draw_line(Vector2(left.x, size.y - border_width * 0.5), tip, INK, border_width)
	draw_line(Vector2(right.x, size.y - border_width * 0.5), tip, INK, border_width)


## "Tap for more": a little ink triangle pointing down in the bottom right corner, bobbing.
func _draw_more() -> void:
	var bob := roundf(sin(time * more_bob_speed * TAU) * 1.5)
	var middle := Vector2(size.x - padding.x * 0.5 - 4.0, size.y - padding.y * 0.5 + 1.0 + bob)
	draw_colored_polygon(PackedVector2Array([middle + Vector2(-4, -3), middle + Vector2(4, -3),
			middle + Vector2(0, 2)]), INK)
