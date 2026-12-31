extends SceneTree
## Packs the WAV files made by build_sounds.py and build_music.py into
## game/audio/bank/ as compressed sound resources.
##
##   godot --headless --path . -s tools/sound/pack_sounds.gd -- <dir with wavs>
##
## They are kept as .res and not .wav because the game's repository sends
## WAV files to Git LFS, which a plain download would not fetch.

const BANK: String = "res://game/audio/bank"
## Names that run round and round.
const LOOPS: Array[String] = ["music_", "crowd_bed"]


func _initialize() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(BANK)
	for old: String in DirAccess.get_files_at(BANK):
		DirAccess.remove_absolute(BANK.path_join(old))
	var total: int = 0
	var count: int = 0
	for file: String in DirAccess.get_files_at(from):
		if not file.ends_with(".wav"):
			continue
		var id: String = file.get_basename()
		var sound: AudioStreamWAV = AudioStreamWAV.load_from_file(from.path_join(file), {"compress/mode": 2})
		if LOOPS.any(func(start: String) -> bool: return id.begins_with(start)):
			sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sound.loop_begin = 0
			sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
		var path: String = BANK.path_join(id + ".res")
		if ResourceSaver.save(sound, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("could not save %s" % path)
			quit(1)
			return
		total += FileAccess.get_file_as_bytes(path).size()
		count += 1
	print("PACK_RESULT sounds=%d bytes=%d" % [count, total])
	quit(0)
