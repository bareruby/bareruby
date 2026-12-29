class Integer
  Primitive.native_def :add, function: :add, returns: Int64, parameters: { self: Int64, other: Int64 }
  Primitive.native_def :one, function: :one, returns: Int, parameters: {}
  Primitive.native_def :low, function: :low, returns: Byte, parameters: { self: Int }
  Primitive.native_def :mask, function: :mask, returns: UInt32, parameters: { self: UInt32, other: UInt32 }
end
def maybe(c) = c ? 5 : nil
a = 1.add(2)
b = 1.one.add(2.one)
c = maybe(true)&.add(3)
d = 1.low
e = d.mask(d)
