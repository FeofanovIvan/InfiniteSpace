class_name ComicCompletionScreen
# MIKA_COMIC_DOWNLOAD_GRID_V1
extends Control

signal continue_pressed

const EXPORTER_SCRIPT := preload("res://mika_motion_comic/scripts/comic_pdf_exporter.gd")
const LANGUAGES := [
	["ru", "Русский"],
	["en", "English"],
	["pt_BR", "Português"],
	["es", "Español"],
	["fr", "Français"],
	["de", "Deutsch"]
]
const COPY := {
	"ru": ["Твой комикс готов", "Скачай полную историю с обеими концовками.", "Язык комикса", "Скачать PDF", "Продолжить", "Создаём PDF...", "PDF сохранён", "Не удалось создать PDF"],
	"en": ["Your comic is ready", "Download the complete story with both endings.", "Comic language", "Download PDF", "Continue", "Creating PDF...", "PDF saved", "Could not create PDF"],
	"pt_BR": ["Seu quadrinho está pronto", "Baixe a história completa com os dois finais.", "Idioma do quadrinho", "Baixar PDF", "Continuar", "Criando PDF...", "PDF salvo", "Não foi possível criar o PDF"],
	"es": ["Tu cómic está listo", "Descarga la historia completa con ambos finales.", "Idioma del cómic", "Descargar PDF", "Continuar", "Creando PDF...", "PDF guardado", "No se pudo crear el PDF"],
	"fr": ["Ta bande dessinée est prête", "Télécharge l’histoire complète avec les deux fins.", "Langue de la BD", "Télécharger le PDF", "Continuer", "Création du PDF...", "PDF enregistré", "Impossible de créer le PDF"],
	"de": ["Dein Comic ist fertig", "Lade die ganze Geschichte mit beiden Enden herunter.", "Sprache des Comics", "PDF herunterladen", "Weiter", "PDF wird erstellt...", "PDF gespeichert", "PDF konnte nicht erstellt werden"]
}

var _drawing: Image
var _panel: Panel
var _title: Label
var _subtitle: Label
var _language_label: Label
var _language: Control
var _language_buttons: Array[Button] = []
var _selected_index: int = 0
var _archive_mode := false
const DOWNLOAD_LABELS := {"ru": "Скачать комикс", "en": "Download comic", "pt_BR": "Baixar quadrinho", "es": "Descargar cómic", "fr": "Télécharger la BD", "de": "Comic herunterladen"}
const BACK_LABELS := {"ru": "Назад к главам", "en": "Back to chapters", "pt_BR": "Voltar aos capítulos", "es": "Volver a los capítulos", "fr": "Retour aux chapitres", "de": "Zurück zu den Kapiteln"}
const SHORT_LANGS := ["RU", "EN", "PT", "ES", "FR", "DE"]
var _progress: ProgressBar
var _status: Label
var _download: Button
var _continue: Button
var _busy := false

func setup(drawing: Image = null, archive_mode: bool = false) -> void:
	_archive_mode = archive_mode
	_drawing = drawing.duplicate() if drawing != null and not drawing.is_empty() else null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_apply_copy()
	resized.connect(_layout)
	_layout()

func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.035, 0.075, 0.96)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = Panel.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("102d4c")
	panel_style.border_color = Color("6bd5f5")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(26)
	panel_style.shadow_color = Color(0, 0, 0, 0.45)
	panel_style.shadow_size = 16
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)
	_title = _label(34, Color.WHITE)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_title)
	_subtitle = _label(20, Color("c5ddeb"))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_subtitle)
	_language_label = _label(18, Color.WHITE)
	_panel.add_child(_language_label)
	_language = Control.new()
	_panel.add_child(_language)
	for index in range(LANGUAGES.size()):
		var button := _button()
		button.name = "ComicLanguage_" + str(LANGUAGES[index][0])
		button.toggle_mode = true
		button.pressed.connect(_choose_language.bind(index))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_language.add_child(button)
		_language_buttons.append(button)
	_select_current_language()

	_progress = ProgressBar.new()
	_progress.min_value = 0
	_progress.max_value = 35
	_progress.value = 0
	_progress.show_percentage = false
	_progress.hide()
	_panel.add_child(_progress)
	_status = _label(15, Color("9bdff2"))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_status)
	_download = _button()
	_download.pressed.connect(_download_pdf)
	_panel.add_child(_download)
	_continue = _button()
	_continue.pressed.connect(func():
		if not _busy:
			continue_pressed.emit()
	)
	_panel.add_child(_continue)
	if MobileLocale != null and MobileLocale.has_signal("language_changed"):
		MobileLocale.language_changed.connect(func(_code: String): _apply_copy())

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", ThemeDB.fallback_font)
	button.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("23557a")
	normal.border_color = Color("6bd5f5")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(18)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("2c729c")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	return button

func _current_copy() -> Array:
	var code := str(MobileLocale.language) if MobileLocale != null else "en"
	if code.to_lower().begins_with("pt"):
		code = "pt_BR"
	else:
		code = code.to_lower().substr(0, 2)
	return COPY.get(code, COPY["en"])

func _apply_copy() -> void:
	if _title == null:
		return
	var copy := _current_copy()
	_title.text = str(copy[0])
	_subtitle.text = str(copy[1])
	_language_label.text = str(copy[2])
	var code := _ui_language()
	_download.text = str(DOWNLOAD_LABELS.get(code, DOWNLOAD_LABELS["en"])) + " · PDF"
	_continue.text = str(BACK_LABELS.get(code, BACK_LABELS["en"])) if _archive_mode else str(copy[4])
	_layout()

func _ui_language() -> String:
	var current := str(MobileLocale.language) if MobileLocale != null else "en"
	return "pt_BR" if current.to_lower().begins_with("pt") else current.to_lower().substr(0, 2)

func _select_current_language() -> void:
	var current := _ui_language()
	var selected := 1
	for index in range(LANGUAGES.size()):
		if str(LANGUAGES[index][0]) == current:
			selected = index
			break
	_choose_language(selected)

func _choose_language(index: int) -> void:
	if _busy or index < 0 or index >= _language_buttons.size():
		return
	_selected_index = index
	for i in range(_language_buttons.size()):
		var button: Button = _language_buttons[i]
		var selected := i == index
		button.set_pressed_no_signal(selected)
		button.text = "%s  %s" % [SHORT_LANGS[i], LANGUAGES[i][1]]
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("205b79") if selected else Color("0b223c")
		normal.border_color = Color("82eeff") if selected else Color("345575")
		normal.set_border_width_all(3 if selected else 1)
		normal.set_corner_radius_all(12)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("2c729c") if selected else Color("173f60")
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("pressed", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("hover_pressed", hover)
		button.add_theme_color_override("font_color", Color("eafaff"))
		button.add_theme_color_override("font_pressed_color", Color("b2ffff"))

func _disable_languages(disabled: bool) -> void:
	for button in _language_buttons:
		button.disabled = disabled

func _layout() -> void:
	if _panel == null or _continue == null:
		return
	var view := size
	if view.x < 160.0 or view.y < 160.0:
		return
	var safe: Rect2 = MobileLocale.safe_rect(view) if MobileLocale != null else Rect2(Vector2.ZERO, view)
	var panel_size := Vector2(minf(safe.size.x * 0.94, 760.0), minf(safe.size.y * 0.94, 680.0))
	_panel.position = safe.position + (safe.size - panel_size) * 0.5
	_panel.size = panel_size
	var pad := maxf(12.0, panel_size.x * 0.055)
	var w := panel_size.x - pad * 2.0
	var h := panel_size.y
	_title.position = Vector2(pad, h * 0.035)
	_title.size = Vector2(w, h * 0.10)
	_title.add_theme_font_size_override("font_size", clampi(roundi(minf(h * 0.063, w / 23.0)), 16, 34))
	_subtitle.position = Vector2(pad, h * 0.135)
	_subtitle.size = Vector2(w, h * 0.12)
	_subtitle.add_theme_font_size_override("font_size", clampi(roundi(minf(h * 0.038, w / 25.0)), 12, 20))
	_language_label.position = Vector2(pad, h * 0.265)
	_language_label.size = Vector2(w, h * 0.055)
	_language_label.add_theme_font_size_override("font_size", clampi(roundi(h * 0.038), 12, 20))
	_language.position = Vector2(pad, h * 0.33)
	_language.size = Vector2(w, h * 0.32)
	var cols := 3 if w >= 480.0 else 2
	var rows := 2 if cols == 3 else 3
	var gap := clampf(h * 0.012, 4.0, 8.0)
	var bw := (w - gap * (cols - 1)) / cols
	var bh := (_language.size.y - gap * (rows - 1)) / rows
	for i in range(_language_buttons.size()):
		var button: Button = _language_buttons[i]
		button.add_theme_font_size_override("font_size", clampi(roundi(minf(bh * 0.43, bw / 10.5)), 10, 21))
		button.position = Vector2((i % cols) * (bw + gap), floori(float(i) / cols) * (bh + gap))
		button.size = Vector2(bw, bh)
	_progress.position = Vector2(pad, h * 0.66)
	_progress.size = Vector2(w, maxf(5.0, h * 0.018))
	_status.position = Vector2(pad, h * 0.685)
	_status.size = Vector2(w, h * 0.08)
	_status.add_theme_font_size_override("font_size", clampi(roundi(h * 0.032), 10, 15))
	_download.position = Vector2(pad, h * 0.775)
	_download.size = Vector2(w, h * 0.10)
	_continue.position = Vector2(pad, h * 0.885)
	_continue.size = Vector2(w, h * 0.085)
	for button in [_download, _continue]:
		button.add_theme_font_size_override("font_size", clampi(roundi(minf(h * 0.043, w / 24.0)), 12, 22))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _download_pdf() -> void:
	if _busy:
		return
	_busy = true
	_download.disabled = true
	_continue.disabled = true
	_disable_languages(true)
	_progress.value = 0
	_progress.show()
	_status.text = str(_current_copy()[5])
	await get_tree().process_frame
	var exporter: ComicPdfExporter = EXPORTER_SCRIPT.new()
	exporter.progress_changed.connect(func(done: int, total: int):
		_progress.max_value = total
		_progress.value = done
	)
	var user_path: String = await exporter.export_pdf(_selected_language(), _drawing, get_tree())
	if user_path.is_empty():
		_status.text = "%s: %s" % [_current_copy()[7], exporter.last_error]
	else:
		var published_path := _publish_pdf(user_path)
		_status.text = "%s\n%s" % [_current_copy()[6], published_path]
		if OS.get_name() not in ["Android", "iOS"]:
			OS.shell_show_in_file_manager(published_path)
	_progress.hide()
	_busy = false
	_download.disabled = false
	_continue.disabled = false
	_disable_languages(false)

func _selected_language() -> String:
	return str(LANGUAGES[_selected_index][0])

func _publish_pdf(user_path: String) -> String:
	var source := ProjectSettings.globalize_path(user_path)
	if OS.get_name() == "iOS":
		return source
	if OS.get_name() == "Android":
		var android_result := _publish_android_download(source, user_path.get_file())
		if not android_result.is_empty():
			return android_result
	var downloads := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if downloads.is_empty():
		return source
	var target := downloads.path_join(user_path.get_file())
	if DirAccess.copy_absolute(source, target) == OK:
		return target
	return source

func _publish_android_download(source: String, file_name: String) -> String:
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		return ""
	var BuildVersion = JavaClassWrapper.wrap("android.os.Build$VERSION")
	if BuildVersion == null or int(BuildVersion.SDK_INT) < 29:
		return ""
	var ContentValues = JavaClassWrapper.wrap("android.content.ContentValues")
	var MediaColumns = JavaClassWrapper.wrap("android.provider.MediaStore$MediaColumns")
	var Downloads = JavaClassWrapper.wrap("android.provider.MediaStore$Downloads")
	var Environment = JavaClassWrapper.wrap("android.os.Environment")
	var values = ContentValues.ContentValues()
	values.put(MediaColumns.DISPLAY_NAME, file_name)
	values.put(MediaColumns.MIME_TYPE, "application/pdf")
	values.put(MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
	var resolver = runtime.getApplicationContext().getContentResolver()
	var uri = resolver.insert(Downloads.EXTERNAL_CONTENT_URI, values)
	if uri == null:
		return ""
	var stream = resolver.openOutputStream(uri)
	if stream == null:
		return ""
	stream.write(FileAccess.get_file_as_bytes(source))
	stream.flush()
	stream.close()
	var exception = JavaClassWrapper.get_exception()
	if exception != null:
		push_warning("Could not publish comic PDF to Android Downloads: " + str(exception))
		return ""
	return "Downloads/" + file_name
