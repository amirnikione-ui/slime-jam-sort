extends SceneTree
## Renders real screenshots of the game (run under Xvfb) so the look can be
## verified without a phone.  xvfb-run -a godot --path . --script res://tools/shots.gd

var main: Control
var out_dir := ""

func _initialize() -> void:
	_go()

func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("saved ", name)

func _go() -> void:
	out_dir = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await create_timer(0.8).timeout
	await _shot("01_menu")

	main.show_levels()
	await create_timer(0.4).timeout
	await _shot("02_levels")

	main.start_level(6)
	await create_timer(0.6).timeout
	await _shot("03_game")

	# pick a jar and pour it somewhere valid for an action shot
	main._on_vial_tapped(0)
	await create_timer(0.25).timeout
	await _shot("04_selected")

	var mv: Array = main._find_hint()
	if mv.size() == 2:
		main._on_vial_tapped(int(mv[0]))
		await process_frame
		main._on_vial_tapped(int(mv[1]))
		await create_timer(0.28).timeout
		await _shot("05_pouring")
		while main.busy:
			await create_timer(0.05).timeout

	main.start_level(38)
	await create_timer(0.6).timeout
	await _shot("06_late_level")

	# fake a win card by solving level 1 quickly
	main.start_level(1)
	await create_timer(0.3).timeout
	for i in range(3):
		main._on_vial_tapped(i)
	for i in range(60):
		if main.won:
			break
		var mv2: Array = main._find_hint()
		if mv2.size() != 2:
			break
		main._on_vial_tapped(int(mv2[0]))
		await process_frame
		main._on_vial_tapped(int(mv2[1]))
		while main.busy:
			await create_timer(0.05).timeout
	await create_timer(0.8).timeout
	await _shot("07_win")
	print("done -> ", out_dir)
	quit()
