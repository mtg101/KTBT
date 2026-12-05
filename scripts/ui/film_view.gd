class_name FilmView
extends TextureRect
## A film playing (Stage 4 of the instant replays: docs/mockups/videos.html): a second or two of
## the recorder's frames (rules/films.gd), kept with the bar as a strip, played where the show had
## a still: 3am's clips, the next-episode teaser, a customer's post, "Previously on…". Its first
## frame until it plays; on a loop, or while hovered (hover_plays), at a speed (slowed behind a
## recap's beat). Crisp, whole art pixels.

const Films = preload("res://scripts/rules/films.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")

var frames: Array = []  # ImageTexture, one a frame
var fps := 12
var speed := 1.0
var loop := true
var playing := false
var hover_plays := false  # (plays while the mouse is over it, back to its first frame after)
var shown := 0
var _elapsed := 0.0


## A kept film ({"file", "frames", "fps"}, from a diary entry) of a bar's, as a FilmView; null if
## it's not there.
static func from_kept(id: String, film: Dictionary) -> FilmView:
	if film.is_empty() or id == "":
		return null
	var path := SaveStore.pictures_folder(id).path_join(str(film.get("file", "")))
	if str(film.get("file", "")) == "" or not FileAccess.file_exists(path):
		return null
	var sheet := Image.load_from_file(path)
	if sheet == null or sheet.is_empty():
		return null
	var view := FilmView.new()
	view.setup(Films.unstrip(sheet, int(film.get("frames", 1))), int(film.get("fps", 12)))
	return view


## Its frames (Images) and how many a second; shows the first.
func setup(images: Array, frames_per_second: int) -> void:
	frames = images.map(func(image): return ImageTexture.create_from_image(image))
	fps = maxi(frames_per_second, 1)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown = 0
	if not frames.is_empty():
		texture = frames[0]


func _ready() -> void:
	mouse_entered.connect(func():
		if hover_plays:
			play())
	mouse_exited.connect(func():
		if hover_plays:
			stop())


func play() -> void:
	playing = true


## Stops, back on its first frame.
func stop() -> void:
	playing = false
	_elapsed = 0.0
	_show(0)


## How long it plays once, at its speed (seconds).
func length() -> float:
	return frames.size() / float(fps) / maxf(speed, 0.01)


func _process(delta: float) -> void:
	if not playing or frames.is_empty():
		return
	_elapsed += delta * speed
	var k := int(_elapsed * fps)
	if k >= frames.size():
		if not loop:
			playing = false
			return
		_elapsed = fmod(_elapsed, frames.size() / float(fps))
		k = int(_elapsed * fps)
	if k != shown:
		_show(k)


func _show(k: int) -> void:
	shown = clampi(k, 0, maxi(frames.size() - 1, 0))
	if not frames.is_empty():
		texture = frames[shown]
