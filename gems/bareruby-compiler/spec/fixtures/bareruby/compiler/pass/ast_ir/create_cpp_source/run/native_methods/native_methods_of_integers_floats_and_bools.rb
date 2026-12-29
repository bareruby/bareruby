class Integer
  Primitive.native_def :+, function: :plus_ovl_int, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :+, function: :plus_ovl_float, returns: Float, parameters: { self: Int, other: Float }
  Primitive.native_def :<=>, function: :cmp_ovl_float, returns: Int?, parameters: { self: Int, other: Float }
end
class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int, line: Bool }
end
a = 1 + 2
b = a + 1.5
c = a <=> b
show(a + 4, true)
