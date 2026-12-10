extends RefCounted
## The atlases are original painted art. The manifest addresses every story cue.
const MANIFEST_PATH := "res://assets/art/manifest.json"
var manifest: Dictionary = {}
var atlases: Dictionary = {}
var audio_cache: Dictionary = {}

func _init() -> void:
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			manifest = parsed

func background(id: String) -> Texture2D:
	return _tile(manifest.get("backgrounds", {}).get(id, {}))

func portrait(id: String) -> Texture2D:
	return _tile(manifest.get("portraits", {}).get(id, {}))

func tint(id: String) -> Color:
	return Color(str(manifest.get("backgrounds", {}).get(id, {}).get("tint", "#ffffff")))

func location_name(id: String) -> String:
	return str(manifest.get("backgrounds", {}).get(id, {}).get("label", id))

func _tile(entry: Dictionary) -> Texture2D:
	if entry.is_empty():
		return null
	var sheet: String = str(entry["sheet"])
	if not atlases.has(sheet):
		var path := "res://assets/art/%s.png" % sheet
		if not ResourceLoader.exists(path):
			return null
		atlases[sheet] = load(path) as Texture2D
	var atlas: Texture2D = atlases[sheet]
	if atlas == null:
		return null
	var columns := int(entry["columns"])
	var rows := int(entry["rows"])
	var index := int(entry["index"])
	var x := index % columns
	var y := floori(float(index) / columns)
	var w := float(atlas.get_width()) / columns
	var h := float(atlas.get_height()) / rows
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = Rect2(x * w + 2.0, y * h + 2.0, w - 4.0, h - 4.0)
	texture.filter_clip = true
	return texture

func audio(folder: String, id: String) -> AudioStream:
	var key := folder + "/" + id
	if audio_cache.has(key):
		return audio_cache[key]
	for ext in ["ogg", "wav", "mp3"]:
		var path := "res://assets/%s/%s.%s" % [folder, id, ext]
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				_loop(stream, folder == "music")
				return stream
	if not manifest.get(folder, []).has(id):
		return null
	# Deterministic synthesizer for named cues without pre-rendered samples.
	var synth: Script = load("res://scripts/score_synth.gd")
	var generated: AudioStreamWAV = synth.render(folder, id)
	_loop(generated, folder == "music")
	audio_cache[key] = generated
	return generated

func _loop(stream: AudioStream, repeat: bool) -> void:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if repeat else AudioStreamWAV.LOOP_DISABLED
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	elif stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = repeat
