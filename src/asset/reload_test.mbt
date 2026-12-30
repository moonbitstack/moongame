// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "AssetPath parses optional sub-asset labels" {
  let plain = @asset.AssetPath::parse("hero.glb")
  assert_eq(plain.path, "hero.glb")
  assert_eq(plain.label, None)
  assert_eq(plain.to_string(), "hero.glb")

  let sub = @asset.AssetPath::parse("scene.glb#Mesh0")
  assert_eq(sub.path, "scene.glb")
  assert_eq(sub.label, Some("Mesh0"))
  assert_eq(sub.to_string(), "scene.glb#Mesh0")
}

///|
test "Assets generational store rejects stale ABA handles" {
  let store : @asset.Assets[String] = @asset.Assets::new()
  let h1 = store.insert("v1")
  assert_eq(store.get(h1), Some("v1"))
  assert_true(store.contains(h1))

  assert_true(store.remove(h1))
  assert_eq(store.get(h1), None)
  assert_false(store.contains(h1))

  let h2 = store.insert("v2")
  assert_eq(h2.slot, h1.slot)
  assert_true(h2.generation > h1.generation)
  assert_eq(store.get(h1), None)
  assert_eq(store.get(h2), Some("v2"))

  match store.replace(h2, "v3") {
    Some(h3) => {
      assert_eq(store.get(h2), None)
      assert_eq(store.get(h3), Some("v3"))
    }
    None => assert_true(false)
  }
}

///|
test "DepGraph cascades reload across cycle safely" {
  let g = @asset.DepGraph::new()
  g.add_dep("tex.png", "mat_a.json")
  g.add_dep("tex.png", "mat_b.json")
  g.add_dep("mat_a.json", "hero.scn")
  g.add_dep("hero.scn", "tex.png")

  let affected = g.cascade_reload("tex.png")
  assert_eq(affected, ["tex.png", "mat_a.json", "mat_b.json", "hero.scn"])
  assert_eq(g.generation("tex.png"), 1)
  assert_eq(g.generation("hero.scn"), 1)
  let evs = g.drain_events()
  assert_eq(evs.length(), 4)
  assert_eq(g.drain_events().length(), 0)
}
