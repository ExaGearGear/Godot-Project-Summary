@tool
extends EditorPlugin

var main_panel_instance

func _enter_tree():
	# On charge la scène de l'interface utilisateur et on l'instancie.
	var main_panel_scene = preload("res://addons/Godot_Project_Summary/ui/main_panel.tscn")
	main_panel_instance = main_panel_scene.instantiate()
	
	# On ajoute le panneau au dock droit de l'éditeur pour qu'il soit visible.
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, main_panel_instance)
	print("Godot_Project_Summary plugin loaded.")

func _exit_tree():
	# On s'assure de nettoyer proprement lorsque le plugin est désactivé.
	if is_instance_valid(main_panel_instance):
		remove_control_from_docks(main_panel_instance)
		main_panel_instance.free()
		print("Godot_Project_Summary plugin unloaded.")
