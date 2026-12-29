class BasicObject
end
class Object < BasicObject
  Primitive.native_def :level=, function: :level, returns: nil, parameters: { value: Int }
  Primitive.native_def :level=, function: :level_nil, returns: Bool, parameters: { value: nil }
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Bool }
end
class NilClass
  Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
end
class Integer
  Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :eq_nil, returns: Bool, parameters: { self: Int, other: nil }
end
def maybe(c) = c ? 3 : nil
x = maybe(true)
show(x == maybe(true))
show(x == maybe(false))
show(maybe(false) == x)
x&.==(maybe(true))
y = (self.level = maybe(false))
self.level = x
