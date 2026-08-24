extends Control
# Ana menu (Faz 8): yeni oyun / devam / cikis.
# Roadmap kurali: kabuk SADECE burada; oyunun kendisi game.tscn'de yasar.
# Bu script game.gd'yi DEGISTIRMEZ: sahne degisimini kendi icinde yapar ve
# Devam akisinda game'in mevcut genel metodu olan load_game(path)'i cagirir.

const GAME_SCENE_PATH := "res://scenes/game.tscn"
# TD-22/A04 + B01: TEK dogruluk noktasi SaveSystem.SAVE_DIR (user://);
# mobilde yazilabilir tek dizin. Duplikasyon kapanmistir.
const DEFAULT_SAVE_DIR := SaveSystem.SAVE_DIR
const MANUAL_SAVE_FILE := "manual.json"
const AUTOSAVE_FILE := "autosave.json"

# Testler gecici kayit dizini kullanabilsin diye acik uyedir;
# normal oyunda gercek kayit dizini kullanilir (game.gd SAVE_DIR ile ayni yer).
var save_dir: String = DEFAULT_SAVE_DIR

@onready var new_game_button: Button = $Layout/VBox/NewGameButton
@onready var continue_button: Button = $Layout/VBox/ContinueButton
@onready var quit_button: Button = $Layout/VBox/QuitButton
@onready var save_hint_label: Label = $Layout/VBox/SaveHint


func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

	# DON'T #7: tum butonlar fare/dokunma ile; klavye baglamasi YOK.
	# Mobilde "Cikis" gizlenir (uygulama sistem geri tusuyla kapanir).
	if OS.has_feature("android"):
		quit_button.visible = false

	_refresh_continue_state()


func preferred_save_file() -> String:
	# Devam tercihi: manual.json varsa o, yoksa autosave.json, hicbiri yoksa "".
	if FileAccess.file_exists(save_dir + MANUAL_SAVE_FILE):
		return MANUAL_SAVE_FILE
	if FileAccess.file_exists(save_dir + AUTOSAVE_FILE):
		return AUTOSAVE_FILE
	return ""


func _refresh_continue_state() -> void:
	var file := preferred_save_file()
	continue_button.disabled = file.is_empty()
	if file.is_empty():
		save_hint_label.text = "Kayit bulunamadi"
	else:
		save_hint_label.text = "Kayit bulundu: " + file


func _on_new_game_pressed() -> void:
	_switch_to_game("")


func _on_continue_pressed() -> void:
	var file := preferred_save_file()
	if file.is_empty():
		return  # savunmaci: buton zaten disabled olmali
	_switch_to_game(ProjectSettings.globalize_path(save_dir + file))


func _on_quit_pressed() -> void:
	get_tree().quit()


func _switch_to_game(load_abs_path: String) -> void:
	# Sahne degisimi menunun isi: game.tscn kok altina kurulur, current_scene
	# devredilir, menu kaldirilir. load_game(path: String) -> bool mutlak yol
	# kabul eder (Faz 4 API); bos yol = taze oyun.
	var packed: PackedScene = load(GAME_SCENE_PATH)
	assert(packed != null, "game.tscn yuklenemedi")
	var game: Node = packed.instantiate()
	var tree := get_tree()
	tree.root.add_child(game)
	tree.current_scene = game
	if not load_abs_path.is_empty():
		var ok: bool = game.load_game(load_abs_path)
		if not ok:
			# Kayit bozuksa oyuncu bos ekranla kalmasin: taze dunya acik kalir.
			push_warning("Devam kaydi yuklenemedi, taze dunya ile devam: " + load_abs_path)
	queue_free()
