class Integer
  Primitive.native_def :f, function: :f_int, returns: Int, parameters: { self: Int, value: Byte }
  Primitive.native_def :g, function: :g_opt, returns: Int?, parameters: { value: Byte? }
end
