@tool
extends PanelContainer

@onready var generate_button: Button = $MarginContainer/VBoxContainer/GenerateButton
@onready var user_task_edit: TextEdit = $MarginContainer/VBoxContainer/UserTaskEdit
@onready var status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var mode_selector: TabContainer = $MarginContainer/VBoxContainer/ModeSelector # Vérifie le chemin !
@onready var target_paths_edit: TextEdit = $"MarginContainer/VBoxContainer/ModeSelector/Sélection Personnalisée/TargetPathsEdit" # Vérifie le chemin !

func _ready():
	# On s'assure que le bouton est bien connecté à sa fonction
	if generate_button:
		generate_button.pressed.connect(generate_and_save_master_prompt)

# --- FONCTION PRINCIPALE ---

func generate_and_save_master_prompt():
	status_label.text = "Génération en cours..."
	generate_button.disabled = true
	
	# Pause pour laisser l'UI se rafraîchir
	await get_tree().create_timer(0.1).timeout
	
	var master_prompt_content = generate_summary_prompt_string()
	
	var file = FileAccess.open("res://Godot_Project_Summary.txt", FileAccess.WRITE)
	if file:
		file.store_string(master_prompt_content)
		status_label.text = "Succès ! Fichier 'Godot_Project_Summary.txt' généré."
		print("Godot_Project_Summary.txt generated successfully!")
	else:
		status_label.text = "ERREUR : Impossible d'écrire le fichier."
		push_error("Failed to write Godot_Project_Summary.txt!")
	
	generate_button.disabled = false

func generate_summary_prompt_string() -> String:
	var prompt_parts = []
	
	# 1. Documents statiques (Toujours inclus)
	prompt_parts.append(get_static_file_content("res://system_prompt.txt", "1. Core Identity & Persona"))
	prompt_parts.append(get_static_file_content("res://GDD.md", "6. Game Design Document"))
	prompt_parts.append(get_static_file_content("res://DevLog.txt", "7. DevLog"))
	
	# 2. Contexte du Projet (Variable selon la sélection)
	prompt_parts.append(get_project_context())
	
	# 3. Tâche utilisateur
	prompt_parts.append("### 9. Initial Task ###\n" + user_task_edit.text)

	return "\n\n---\n\n".join(prompt_parts)

# --- FONCTIONS DE GÉNÉRATION DE CONTENU ---

func get_project_context() -> String:
	var context_parts = []
	var paths_to_scan: Array[String] = []
	
	# Vérification du mode choisi via les onglets
	# Onglet 0 = Tout le projet, Onglet 1 = Sélection
	if mode_selector.current_tab == 0:
		context_parts.append("MODE: FULL PROJECT SCAN (res://)\n")
		paths_to_scan = ["res://"]
	else:
		context_parts.append("MODE: CUSTOM SELECTION\n")
		# On récupère les chemins ligne par ligne depuis le TextEdit
		for line in target_paths_edit.text.split("\n", false):
			var clean = line.strip_edges()
			if clean != "":
				paths_to_scan.append(clean)
	
	if paths_to_scan.is_empty():
		return "### 8. Project Context ###\n\n(Aucun chemin sélectionné)"

	context_parts.append("#### 8.1. Project Settings ####\n" + get_project_settings())
	
	# On utilise une nouvelle fonction générique qui accepte une liste de chemins
	context_parts.append("#### 8.2. Resource Files ####\n" + get_content_from_path_list(paths_to_scan, ["tres", "gdshader"]))
	context_parts.append("#### 8.3. Scene Structures ####\n" + get_scenes_from_path_list(paths_to_scan))
	context_parts.append("#### 8.4. Codebase ####\n" + get_content_from_path_list(paths_to_scan, ["gd"]))
	
	return "### 8. Project Context ###\n\n" + "\n\n".join(context_parts)

func get_content_from_path_list(root_paths: Array[String], extensions: PackedStringArray) -> String:
	var all_text = []
	for root_path in root_paths:
		# Si c'est un dossier, on scanne tout le contenu
		if DirAccess.dir_exists_absolute(root_path):
			var files = find_files_recursively(root_path, extensions)
			for f in files:
				all_text.append(read_file_content(f))
		# Si c'est un fichier direct
		elif FileAccess.file_exists(root_path):
			if extensions.has(root_path.get_extension()):
				all_text.append(read_file_content(root_path))
	
	if all_text.is_empty(): return "(Aucun fichier trouvé)"
	return "\n".join(all_text)

func get_scenes_from_path_list(root_paths: Array[String]) -> String:
	var all_scenes_text = []
	var scenes_to_process: Array[String] = []

	for root_path in root_paths:
		if DirAccess.dir_exists_absolute(root_path):
			scenes_to_process.append_array(find_files_recursively(root_path, ["tscn"]))
		elif FileAccess.file_exists(root_path) and root_path.get_extension() == "tscn":
			scenes_to_process.append(root_path)

	for scene_path in scenes_to_process:
		all_scenes_text.append("--- SCENE: %s ---" % scene_path)
		var packed_scene = load(scene_path)
		if packed_scene:
			var scene_instance = packed_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			if scene_instance:
				all_scenes_text.append(parse_node_recursively(scene_instance, 0))
				scene_instance.free()
	
	if all_scenes_text.is_empty(): return "(Aucune scène trouvée)"
	return "\n".join(all_scenes_text)

# Helper pour lire un fichier

func read_file_content(path: String) -> String:
	var file = FileAccess.open(path, FileAccess.READ)
	if file:
		return "--- FILE: %s ---\n%s" % [path, file.get_as_text()]
	return ""


func get_project_settings() -> String:
	if not FileAccess.file_exists("res://project.godot"): return "[Fichier project.godot non trouvé]"
	var file = FileAccess.open("res://project.godot", FileAccess.READ)
	return "--- START OF PROJECT SETTINGS ---\n" + file.get_as_text() + "\n--- END OF PROJECT SETTINGS ---"

func get_all_scene_structures() -> String:
	var all_scenes_text = ["--- START OF SCENE STRUCTURES ---"]
	var scene_files = find_files_recursively("res://", ["tscn"])
	for scene_path in scene_files:
		all_scenes_text.append("--- SCENE: %s ---" % scene_path)
		var packed_scene = load(scene_path)
		if packed_scene:
			var scene_instance = packed_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
			if scene_instance:
				all_scenes_text.append(parse_node_recursively(scene_instance, 0))
				scene_instance.free()
	all_scenes_text.append("--- END OF SCENE STRUCTURES ---")
	return "\n".join(all_scenes_text)

# --- FONCTIONS UTILITAIRES ---

func find_files_recursively(path: String, extensions: PackedStringArray) -> Array[String]:
	var files : Array[String] = []
	var dir = DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			var full_path = path.path_join(file_name)
			# On ignore le dossier de l'addon lui-même pour éviter l'auto-référence
			if dir.current_is_dir() and file_name != "." and file_name != ".." and not full_path.begins_with("res://addons"):
				files.append_array(find_files_recursively(full_path, extensions))
			elif extensions.has(file_name.get_extension().to_lower()):
				files.append(full_path)
			file_name = dir.get_next()
	return files


func parse_node_recursively(node: Node, depth: int) -> String:
	var indent = "> ".repeat(depth)
	var node_text = "%s%s (%s)\n" % [indent, node.name, node.get_class()]
	
	# Ajout du script si présent
	if node.get_script() and node.get_script().get_path():
		node_text += "%s> script: %s\n" % [indent, node.get_script().get_path()]
	
	# --- NOUVEAU : Détection détaillée pour AnimationTree ---
	if node is AnimationTree:
		# On ajoute un niveau d'indentation supplémentaire pour les détails
		node_text += get_animation_tree_details(node, indent + "  ")
	# --------------------------------------------------------

	for child in node.get_children():
		node_text += parse_node_recursively(child, depth + 1)
	return node_text

func get_static_file_content(file_path: String, header: String) -> String:
	var content = "### %s ###\n" % header
	if FileAccess.file_exists(file_path):
		var file = FileAccess.open(file_path, FileAccess.READ)
		content += file.get_as_text()
	else:
		content += "[Fichier non trouvé: %s]" % file_path
	return content

func get_animation_tree_details(anim_tree: AnimationTree, indent: String) -> String:
	if not anim_tree.tree_root:
		return "%s- [AnimationTree Vide]\n" % indent

	var details = ""
	var root = anim_tree.tree_root
	
	# --- CAS 1 : StateMachine (Inchangé, car ça fonctionne bien) ---
	if root is AnimationNodeStateMachine:
		details += "%s- Type: AnimationNodeStateMachine\n" % indent
		var count = root.get_transition_count()
		if count > 0:
			details += "%s- Transitions Logic:\n" % indent
			var advance_mode_names = ["Disabled", "Enabled", "Auto"] 
			var switch_mode_names = ["Immediate", "Sync", "AtEnd"]
			for i in range(count):
				var from_node = root.get_transition_from(i)
				var to_node = root.get_transition_to(i)
				var transition = root.get_transition(i)
				if transition:
					# Sécurité sur les indices d'Enum
					var adv_idx = transition.advance_mode
					var sw_idx = transition.switch_mode
					var adv_mode = advance_mode_names[adv_idx] if adv_idx < advance_mode_names.size() else str(adv_idx)
					var sw_mode = switch_mode_names[sw_idx] if sw_idx < switch_mode_names.size() else str(sw_idx)
					
					var logic_trigger = ""
					if transition.advance_condition != StringName(): logic_trigger = " [Condition: %s]" % transition.advance_condition
					elif transition.advance_expression != "": logic_trigger = " [Expr: %s]" % transition.advance_expression
					
					details += "%s  * %s -> %s | Mode: %s | Switch: %s%s\n" % [indent, from_node, to_node, adv_mode, sw_mode, logic_trigger]
		else:
			details += "%s  (Pas de transitions définies)\n" % indent

	# --- CAS 2 : BlendTree (CORRIGÉ) ---
	elif root is AnimationNodeBlendTree:
		details += "%s- Type: AnimationNodeBlendTree\n" % indent
		details += "%s- Internal Nodes:\n" % indent
		
		# Astuce : On parcourt les propriétés pour trouver les noms des nœuds internes
		# Les propriétés ressemblent à "nodes/NomDuNoeud/node"
		var found_nodes = false
		for property in root.get_property_list():
			var prop_name = property.name
			if prop_name.begins_with("nodes/") and prop_name.ends_with("/node"):
				# Ex: nodes/Run/node -> On extrait "Run"
				var parts = prop_name.split("/")
				if parts.size() >= 3:
					var node_name = parts[1]
					# Maintenant qu'on a le nom, on peut récupérer l'objet noeud
					if root.has_node(node_name):
						var sub_node = root.get_node(node_name)
						var type = sub_node.get_class() if sub_node else "Unknown"
						
						# Si c'est une animation, on récupère son nom
						var extra = ""
						if sub_node is AnimationNodeAnimation:
							extra = " (Anim: '%s')" % sub_node.animation
						
						details += "%s  * Node '%s': %s%s\n" % [indent, node_name, type, extra]
						found_nodes = true
		
		if not found_nodes:
			details += "%s  (Aucun noeud interne trouvé ou structure vide)\n" % indent
			
	else:
		details += "%s- Root Type: %s\n" % indent

	return details
