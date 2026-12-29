class BasicObject
end
class Object < BasicObject
end

class Integer
  Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
end
def id(x) = x
id(1.byte)
id(1)
