class Integer
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
  def x = 1
  def x=(v)
    v
  end
end
r = (2.x += 1.5)
