///|
/// Add a dynamic circle body to a 2D world.
pub fn add_circle(
  w : @p2d.World2D,
  x : Double,
  y : Double,
  mass : Double,
  r : Double,
) -> Int32 {
  w.add_body(@p2d.Body2D::dynamic(x, y, mass, @spec.Shape2D::Circle(r)))
}
