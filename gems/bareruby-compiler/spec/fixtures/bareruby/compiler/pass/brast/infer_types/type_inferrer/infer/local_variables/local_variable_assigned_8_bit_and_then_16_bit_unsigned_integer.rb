class Integer
  Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
  Primitive.native_def :half, function: :half, returns: UInt16, parameters: {}
end
a = 1.byte
a = 1.half
