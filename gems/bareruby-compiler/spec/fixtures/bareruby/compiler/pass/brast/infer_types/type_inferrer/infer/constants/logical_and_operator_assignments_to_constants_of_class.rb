class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :+, function: :add, returns: Int, parameters: { self: Int, other: Int }
end
class Q2
  W ||= 5
  V = 1
  V &&= 2
  U = 1
  U += 3
end
