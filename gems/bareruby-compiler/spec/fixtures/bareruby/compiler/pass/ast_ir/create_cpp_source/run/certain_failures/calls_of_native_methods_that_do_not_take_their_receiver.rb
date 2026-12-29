class Integer
  Primitive.native_def :next, function: :next, returns: Int, parameters: { self: Int }
  Primitive.native_def :zero, function: :zero, returns: Int, parameters: {}
  Primitive.native_def :pick, function: :pick, returns: Int, parameters: { other: Int }
end
a = 1
b = a.zero
c = a.next.zero
d = a.next.pick(a.next)
a.next.pick(b.next)
