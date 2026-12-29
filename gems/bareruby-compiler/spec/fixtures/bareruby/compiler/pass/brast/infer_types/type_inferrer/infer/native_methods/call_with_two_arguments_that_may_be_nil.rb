class Integer
  Primitive.native_def :pair, function: :pair_int, returns: Int, parameters: { x: Int, y: Int }
  Primitive.native_def :pair, function: :pair_nil, returns: Int, parameters: { x: nil, y: Int }
end
t = true
a = (t ? 1 : nil)
r = 2.pair(a, a)
