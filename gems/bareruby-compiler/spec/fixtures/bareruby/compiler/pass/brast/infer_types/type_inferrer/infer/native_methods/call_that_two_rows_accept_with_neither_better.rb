class Integer
  Primitive.native_def :g, function: :g_left, returns: Int, parameters: { left: Int64, right: Int }
  Primitive.native_def :g, function: :g_right, returns: Float, parameters: { left: Int, right: Int64 }
end
a = 1.g(1, 1)
