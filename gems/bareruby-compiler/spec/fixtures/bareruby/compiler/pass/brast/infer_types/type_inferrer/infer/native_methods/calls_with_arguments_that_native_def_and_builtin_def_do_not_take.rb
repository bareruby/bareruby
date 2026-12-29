class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
end
class Integer
  Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
end
q = 1.+(2, 3)
r = 1.+
s = 1.+(2, k: 3)
t = block_given?(1)
b = true
n = (b ? 1 : nil)
u = 1.+(n, 3)
