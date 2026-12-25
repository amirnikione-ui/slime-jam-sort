extends SceneTree
## Renders real screenshots of the game (run under Xvfb) so the look can be
## verified without a phone:  xvfb-run -a godot --path . --script res://tools/shots.gd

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
	var prog := root.get_node_or_null("Progress")
	if prog:
		# a believable mid-game save so the shots show real progression
		prog.unlocked_level = 27
		prog.coins = 480
		for i in range(1, 27):
			prog.stars[i] = 3 if i % 4 else 2
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	await _shot("01_menu")

	main.show_chapters()
	await create_timer(0.6).timeout
	await _shot("02_chapters")

	main.show_levels(2)
	await create_timer(0.5).timeout
	await _shot("03_levels")

	main.start_level(13)
	await create_timer(1.4).timeout
	await _shot("04_game")

	main._on_vial_tapped(0)
	await create_timer(0.25).timeout
	await _shot("05_selected")

	var mv: Array = main._find_hint()
	if mv.size() == 2:
		main._on_vial_tapped(int(mv[0]))
		await process_frame
		main._on_vial_tapped(int(mv[1]))
		await create_timer(0.30).timeout
		await _shot("06_pouring")
		while main.busy:
			await create_timer(0.05).timeout

	main.start_level(57)
	await create_timer(1.4).timeout
	await _shot("07_late_level")

	main.start_level(31)
	await create_timer(0.4).timeout
	main._show_win(3, 12, 51)
	await create_timer(1.3).timeout
	await _shot("08_win")

	main.show_settings()
	await create_timer(0.5).timeout
	await _shot("09_settings")

	if prog:
		prog.colorblind = true
	main.start_level(23)
	await create_timer(1.3).timeout
	await _shot("10_colorblind")
	if prog:
		prog.colorblind = false

	print("done -> ", out_dir)
	quit()
