def main() -> None:
    # 1. Fixed-timestep accumulator reference: fixed_dt = 0.02
    fixed_dt = 0.02
    acc = 0.0
    steps = []
    for dt in [0.05, 0.05]:
        acc += dt
        n = 0
        while acc >= fixed_dt - 1e-12:
            acc -= fixed_dt
            n += 1
        steps.append(n)
    print(f"Fixed steps={steps}, remainder={acc:.6f}")
    assert steps == [2, 3] and abs(acc) < 1e-9

    # 2. Hierarchical transform propagation: parent(10,5) + child(3,-2) + grandchild(1,4)
    p = (10.0, 5.0)
    c = (p[0] + 3.0, p[1] - 2.0)
    g = (c[0] + 1.0, c[1] + 4.0)
    print(f"Hierarchy: child={c} grandchild={g}")
    assert c == (13.0, 3.0) and g == (14.0, 7.0)
    print("verify_game_ref OK")


if __name__ == "__main__":
    main()
