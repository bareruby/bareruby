class Integer
  Primitive.native_def :small, function: :small, returns: Int16, parameters: {}
  Primitive.native_def :wide, function: :wide_32, returns: Int32, parameters: { other: Int32 }
  Primitive.native_def :wide, function: :wide_64, returns: Int64, parameters: { other: Int64 }
end
a = 1.wide(1.small)
