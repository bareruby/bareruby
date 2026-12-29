class Integer
  Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :add, function: :add_float, returns: Float, parameters: { other: Float }
end
a = 1.add(1.5)
