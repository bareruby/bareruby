class Integer
  Primitive.native_def :h, function: :h_float, returns: Float, parameters: { value: Float }
end
a = 1.h(1)
