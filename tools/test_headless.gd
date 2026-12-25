extends SceneTree
## Headless smoke test: boots the real scene, builds every level, plays a few
## pours through the real input path and finishes level 1 to exercise the win
## flow. Run: godot --headless --path . --script res://tools/test_headless.gd

var main: Control
var prog: Node
var failures: Array[String] = []

func _initialize() -> void:
	_run()

func _fail(msg: String) -> void:
	failures.append(msg)
	print("FAIL: ", msg)


# ---------------------------------------------------------------- solver (test only)
func _key(board: Array) -> String:
	var parts: Array[String] = []
	for v in board:
		var xs: Array[String] = []
		for c in (v as Array):
			xs.append(str(c))
		parts.append(",".join(xs))
	parts.sort()
	return "|".join(parts)

func _solved(board: Array, cap: int) -> bool:
	for v in board:
		var a: Array = v
		if a.is_empty():
			continue
		if a.size() != cap:
			return false
		for c in a:
			if c != a[0]:
				return false
	return true

func _pour_copy(board: Array, s: int, t: int, cap: int) -> Variant:
	if s == t:
		return null
	var src: Array = (board[s] as Array).duplicate()
	var dst: Array = (board[t] as Array).duplicate()
	if src.is_empty() or dst.size() >= cap:
		return null
	var top: int = int(src[src.size() - 1])
	if dst.is_empty():
		var uniform := true
		for c in src:
			if c != top:
				uniform = false
		if uniform and src.size() == cap:
			return null
	elif int(dst[dst.size() - 1]) != top:
		return null
	var amount: int = mini(cap - dst.size(), _top_run_count(src, top))
	for _i in range(amount):
		dst.append(src.pop_back())
	var out: Array = []
	for i in range(board.size()):
		if i == s:
			out.append(src)
		elif i == t:
			out.append(dst)
		else:
			out.append((board[i] as Array).duplicate())
	return out

func _top_run_count(arr: Array, c: int) -> int:
	var k := 0
	for i in range(arr.size() - 1, -1, -1):
		if int(arr[i]) == c:
			k += 1
		else:
			break
	return k

func _solve(board: Array, cap: int, limit: int = 60000) -> Array:
	var queue: Array = [[board, []]]
	var seen := {_key(board): true}
	var nodes := 0
	while not queue.is_empty():
		nodes += 1
		if nodes > limit:
			return []
		var cur: Array = queue.pop_front()
		var b: Array = cur[0]
		var path: Array = cur[1]
		if _solved(b, cap):
			return path
		for s in range(b.size()):
			for t in range(b.size()):
				var nb: Variant = _pour_copy(b, s, t, cap)
				if nb == null:
					continue
				var k := _key(nb)
				if seen.has(k):
					continue
				seen[k] = true
				queue.append([nb, path + [[s, t]]])
	return []

func _play_solution(path: Array) -> bool:
	for mv in path:
		main._on_vial_tapped(int(mv[0]))
		await process_frame
		main._on_vial_tapped(int(mv[1]))
		var waited := 0.0
		while main.busy and waited < 4.0:
			await create_timer(0.04).timeout
			waited += 0.04
		if not main.busy and main.moves == 0:
			return false
	return main.won

func _run() -> void:
	Engine.time_scale = 4.0
	var scene: PackedScene = load("res://scenes/Main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	prog = root.get_node_or_null("Progress")
	if prog == null:
		_fail("Progress autoload missing")
		quit(1)
		return
	await process_frame
	await process_frame

	if main.levels.size() != 40:
		_fail("expected 40 levels, got %d" % main.levels.size())

	# 1) every level builds a full board without errors
	for n in range(1, main.levels.size() + 1):
		main.start_level(n)
		await process_frame
		var expect: int = (main.levels[n - 1]["vials"] as Array).size()
		if main.vials.size() != expect:
			_fail("level %d vial count %d != %d" % [n, main.vials.size(), expect])
		if main.vial_nodes.size() != expect:
			_fail("level %d vial nodes %d != %d" % [n, main.vial_nodes.size(), expect])
		for v in main.vials:
			if (v as Array).size() > main.cap:
				_fail("level %d overflows a jar" % n)
	print("built all %d levels" % main.levels.size())

	# 2) block illegal moves
	main.start_level(1)
	await process_frame
	var before: int = main.moves
	main._on_vial_tapped(0)
	var chosen: int = main.selected
	# try pouring into a jar with a different top colour -> must be rejected
	for t in range(main.vials.size()):
		if t != chosen and not main._can_pour(chosen, t):
			main._on_vial_tapped(t)
			break
	await create_timer(0.2).timeout
	if main.moves != before:
		_fail("illegal pour was accepted")
	print("illegal move rejected ok")

	# 3) solve levels 1-4 with a real solver, then replay the solution through
	#    the actual tap -> pour -> win flow
	for n in [1, 2, 3, 4]:
		main.start_level(n)
		await process_frame
		var board: Array = []
		for v in main.vials:
			board.append((v as Array).duplicate())
		var path: Array = _solve(board, main.cap)
		if path.is_empty():
			_fail("level %d has no solution found by solver" % n)
			continue
		var ok: bool = await _play_solution(path)
		if ok:
			print("level %d solved via UI in %d moves (par %d)" % [n, main.moves, main.par])
		else:
			_fail("level %d did not register a win after a valid solution" % n)
		await create_timer(0.5).timeout

	# 4) undo + hint + reset paths
	main.start_level(2)
	await process_frame
	var mv2: Array = main._find_hint()
	main._on_vial_tapped(int(mv2[0]))
	await process_frame
	main._on_vial_tapped(int(mv2[1]))
	await create_timer(1.2).timeout
	main._on_undo()
	await process_frame
	main._on_hint()
	await process_frame
	print("undo/hint paths ok, moves=%d history=%d" % [main.moves, main.history.size()])

	# 5) menu + level select screens
	main.show_menu()
	await process_frame
	main.show_levels()
	await process_frame
	print("menu + level select ok")

	print("\n==== RESULT: %s (%d failures) ====" % ["PASS" if failures.is_empty() else "FAIL", failures.size()])
	quit(0 if failures.is_empty() else 1)
