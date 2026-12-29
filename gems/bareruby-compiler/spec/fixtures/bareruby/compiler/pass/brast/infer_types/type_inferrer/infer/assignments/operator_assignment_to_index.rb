class Integer
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
  def [](i) = i
  def []=(i, v)
    v
  end
end
r = (2[1] += 2)
