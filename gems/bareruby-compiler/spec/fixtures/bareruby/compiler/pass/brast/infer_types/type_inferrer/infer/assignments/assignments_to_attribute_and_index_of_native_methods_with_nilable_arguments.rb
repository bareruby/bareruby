class Integer
  Primitive.native_def :x=, function: :set_x, returns: Int, parameters: { v: Int }
  Primitive.native_def :[]=, function: :store, returns: Int, parameters: { i: Int, v: Int }
end
t = true
a = (t ? 1 : nil)
c = 1
c.x = a
c[a] = a
