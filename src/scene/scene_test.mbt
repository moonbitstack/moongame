///|
test "scene graph sums transforms along a deep hierarchy" {
  let scene = @scene.SceneGraph::new()
  let a = scene.spawn_node("a", 1.0, 2.0)
  let b = scene.spawn_node("b", 3.0, 4.0, parent=a)
  let c = scene.spawn_node("c", -5.0, 6.0, parent=b)
  let d = scene.spawn_node("d", 7.0, -8.0, parent=c)
  scene.propagate_transforms()
  assert_eq(scene.global_position(a), Some((1.0, 2.0)))
  assert_eq(scene.global_position(b), Some((4.0, 6.0)))
  assert_eq(scene.global_position(c), Some((-1.0, 12.0)))
  assert_eq(scene.global_position(d), Some((6.0, 4.0)))
}

///|
test "scene graph keeps sibling subtrees independent and propagation idempotent" {
  let scene = @scene.SceneGraph::new()
  let left = scene.spawn_node("left", -4.0, 1.5)
  let left_child = scene.spawn_node("left_child", 2.0, 2.0, parent=left)
  let right = scene.spawn_node("right", 9.0, -3.0)
  let right_child = scene.spawn_node("right_child", -1.0, 5.5, parent=right)
  scene.propagate_transforms()
  scene.propagate_transforms()
  assert_eq(scene.global_position(left_child), Some((-2.0, 3.5)))
  assert_eq(scene.global_position(right_child), Some((8.0, 2.5)))
  assert_eq(scene.global_position(left), Some((-4.0, 1.5)))
  assert_eq(scene.global_position(right), Some((9.0, -3.0)))
}

///|
test "scene graph reports nothing for an entity that is not a node" {
  let scene = @scene.SceneGraph::new()
  let loose = scene.world.spawn()
  assert_eq(scene.global_position(loose), None)
  let node = scene.spawn_node("node", 0.0, 0.0)
  scene.propagate_transforms()
  assert_eq(scene.global_position(loose), None)
  assert_eq(scene.global_position(node), Some((0.0, 0.0)))
}
