extends RefCounted


func test_jolt_is_in_use() -> String:
	if ProjectSettings.get_setting("physics/3d/physics_engine") != "Jolt Physics":
		return "Jolt is not chosen"
	var tree := Engine.get_main_loop() as SceneTree
	var ball := RigidBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	ball.add_child(shape)
	tree.root.add_child(ball)
	for i in 30:
		await tree.physics_frame
	var fell := -ball.position.y
	ball.queue_free()
	return "" if fell > 0.15 and fell < 0.5 else "a ball fell %.2f m in a quarter of a second" % fell
