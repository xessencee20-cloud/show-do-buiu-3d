extends Node

## Bootstrap leve que carrega patches incrementais (patches/update.pck) baixados pelo Launcher
## antes de inicializar a cena principal do SHOW DO BUIU 3D.


func _ready() -> void:
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	var patch_candidates := [
		exe_dir.path_join("patches").path_join("update.pck"),
		OS.get_user_data_dir().path_join("patches").path_join("update.pck"),
	]
	for patch_path in patch_candidates:
		if FileAccess.file_exists(patch_path):
			var ok: bool = ProjectSettings.load_resource_pack(patch_path, true)
			if ok:
				break
	get_tree().change_scene_to_file.call_deferred("res://scenes/Main.tscn")
