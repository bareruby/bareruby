class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Bool }
  Primitive.native_def :show, function: :show_int, returns: nil, parameters: { value: Int }
  Primitive.native_def :show, function: :show_nil, returns: nil, parameters: { value: nil }
end
class Integer
  Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :eq_nil, returns: Bool, parameters: { self: Int, other: nil }
  Primitive.native_def :<=>, function: :cmp_int, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<=>, function: :cmp_nil, returns: nil, parameters: { self: Int, other: nil }
  Primitive.native_def :+, function: :plus_int, returns: Int, parameters: { self: Int, other: Int }
end
def maybe(c) = c ? 3 : nil
x = maybe(true)
show(3 == x)
show(3 == maybe(false))
show(3 <=> x)
show(3 <=> maybe(false))
show(3 + x)
