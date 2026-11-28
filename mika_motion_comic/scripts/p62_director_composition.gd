extends Control
## P62-only live composition: sample the original page texture; no baked panels.
const ROOT: String = "res://mika_motion_comic/adaptive_pilot/ch06_p02/director_v2/"
# Inscribed frame bounds, based on the localized page. Index 1 shares the first image.
const REGIONS = [Rect2(0.025,0.022,0.453,0.218), Rect2(0.025,0.022,0.453,0.218), Rect2(0.533,0.022,0.434,0.218), Rect2(0.027,0.255,0.316,0.216), Rect2(0.39,0.255,0.578,0.216), Rect2(0.708,0.255,0.26,0.216), Rect2(0.025,0.487,0.367,0.325), Rect2(0.398,0.535,0.571,0.235), Rect2(0.029,0.827,0.218,0.153), Rect2(0.274,0.827,0.228,0.153), Rect2(0.538,0.827,0.216,0.153), Rect2(0.794,0.827,0.175,0.153)]
var page: Texture2D
var locale: String = "ru"
var scene: int = -1
var card: int = -1
var old_scene: int = -1
var old_card: int = -1
var elapsed: float = 1.0
var seconds: float = 0.0
var drawn: bool = false
var textures: Dictionary = {}
var cue_drawn: int = -1
var cue: int = -1
var motion: float = 0.0
var old_motion: float = 0.0
var entry_duration: float = 0.0
var entry_elapsed: float = 0.0

func begin_fade_in(duration: float) -> void:
    entry_duration = duration
    entry_elapsed = 0.0
    modulate.a = 0.0

func set_source(source: Texture2D, language: String) -> void:
    if page != source or locale != language:
        page = source
        locale = language
        textures.clear()
        scene = -1
        old_scene = -1
        drawn = false

func _card_texture(id: int, variant: String) -> Texture2D:
    if id < 0:
        return null
    var key: String = "%d_%s" % [id, variant]
    if textures.has(key):
        return textures[key] as Texture2D
    var path: String = ROOT + locale + "/" + key + ".svg"
    var tex: Texture2D = null
    if ResourceLoader.exists(path):
        tex = ResourceLoader.load(path) as Texture2D
    if tex == null and FileAccess.file_exists(path):
        var im: Image = Image.new()
        if im.load_svg_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
            tex = ImageTexture.create_from_image(im)
    if tex != null:
        textures[key] = tex
    return tex

func present(next_scene: int, next_card: int, next_cue: int, duration: float, delta: float, next_motion: float) -> void:
    if scene != next_scene or card != next_card:
        old_scene = scene
        old_card = card
        old_motion = motion
        scene = next_scene
        motion = 0.0
        card = next_card
        elapsed = 0.0
        seconds = maxf(0.0, duration) if old_scene >= 0 else 0.0
        drawn = false
    cue = next_cue
    motion = maxf(motion,next_motion) if scene in [2,3] else 0.0
    if entry_duration > 0.0:
        entry_elapsed = minf(entry_duration,entry_elapsed+maxf(0.0,delta))
        var f: float = entry_elapsed/entry_duration
        modulate.a = f*f*(3.0-2.0*f)
    elapsed = minf(seconds, elapsed + maxf(0.0, delta))
    show()
    queue_redraw()

func settled() -> bool:
    return drawn and cue_drawn == cue and elapsed >= seconds and entry_elapsed >= entry_duration and page != null

func _fit(aspect: float, region: Rect2) -> Rect2:
    var w: float = minf(region.size.x, region.size.y * aspect)
    var h: float = w / maxf(0.001, aspect)
    var extent: Vector2 = Vector2(w, h)
    return Rect2(region.get_center() - extent * 0.5, extent)

func _layout(which: int, id: int) -> Array[Rect2]:
    var w: float = size.x
    var h: float = size.y
    if id < 0:
        return [Rect2(w*0.025,h*0.025,w*0.95,h*0.95), Rect2()]
    if which == 7:
        return [Rect2(w*0.025,h*0.018,w*0.95,h*0.59), Rect2(w*0.035,h*0.625,w*0.93,h*0.36)]
    if which == 4:
        return [Rect2(w*0.025,h*0.018,w*0.95,h*0.655), Rect2(w*0.035,h*0.685,w*0.93,h*0.295)]
    # Portrait or compact image and large speech card stay in distinct slots.
    return [Rect2(w*0.025,h*0.025,w*0.505,h*0.95), Rect2(w*0.55,h*0.05,w*0.425,h*0.90)]

func _paint(which: int, id: int, alpha: float, with_card: bool, push: float = 0.0) -> void:
    if which < 0 or page == null:
        return
    var bg: Color = Color("#fffdf9") if which in [6,7] else Color("#0b1429")
    bg.a = alpha
    draw_rect(Rect2(Vector2.ZERO,size),bg)
    var regions: Array[Rect2] = _layout(which,id)
    var unit: Rect2 = REGIONS[which]
    var extent: Vector2 = page.get_size()
    var src: Rect2 = Rect2(unit.position*extent,unit.size*extent)
    var dst: Rect2 = _fit(src.size.x/maxf(1.0,src.size.y),regions[0])
    # A subtle optical push, not a baked crop or a movement toward text.
    var u: float = clampf(push,0.0,1.0)
    u = u*u*(3.0-2.0*u)
    var inner: Vector2 = src.size*(1.0-0.035*u)
    src = Rect2(src.get_center()-inner*0.5,inner)
    draw_texture_rect_region(page,dst,src,Color(1.0,1.0,1.0,alpha),false,true)
    if with_card and id >= 0:
        var tex: Texture2D = _card_texture(id,"wide" if which in [4,7] else "side")
        if tex != null:
            var card_rect: Rect2 = _fit(float(tex.get_width())/maxf(1.0,float(tex.get_height())),regions[1])
            draw_texture_rect(tex,card_rect,false,Color(1.0,1.0,1.0,alpha))

func _draw() -> void:
    if scene < 0 or page == null or size.x < 2.0 or size.y < 2.0:
        return
    var t: float = 1.0 if seconds <= 0.0 else clampf(elapsed/seconds,0.0,1.0)
    var eased: float = t*t*(3.0-2.0*t)
    if t < 1.0 and old_scene >= 0:
        # Keep the previous drawing visible until the dissolve has finished.
        # Never show a label on a different drawing; only one card can be painted.
        if old_scene == scene:
            _paint(scene,card,1.0,false,motion)
            if t >= 0.55:
                var tex: Texture2D = _card_texture(card,"wide" if scene in [4,7] else "side")
                if tex != null:
                    var dst: Rect2 = _fit(float(tex.get_width())/maxf(1.0,float(tex.get_height())),_layout(scene,card)[1])
                    draw_texture_rect(tex,dst,false,Color(1.0,1.0,1.0,clampf((t-0.55)/0.45,0.0,1.0)))
        else:
            _paint(old_scene,old_card,1.0,false,old_motion)
            _paint(scene,card,eased,false,motion)
    else:
        _paint(scene,card,1.0,entry_elapsed >= entry_duration,motion)
    drawn = card < 0 or _card_texture(card,"wide" if scene in [4,7] else "side") != null
    cue_drawn = cue
