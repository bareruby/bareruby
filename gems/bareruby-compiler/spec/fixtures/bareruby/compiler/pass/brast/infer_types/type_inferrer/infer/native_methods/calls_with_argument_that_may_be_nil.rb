class Integer
  Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
  Primitive.native_def :sub, function: :sub_int, returns: Int, parameters: { other: Int }
end
t = true
a = (t ? 1 : nil)
r = 2.add(a)
s = 2.sub(a)
