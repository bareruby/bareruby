class Integer
  Primitive.native_def :f, function: :f_32, returns: Int, parameters: { self: Int }
  Primitive.native_def :f, function: :f_64, returns: Float, parameters: { self: Int64 }
end
a = 1.f
