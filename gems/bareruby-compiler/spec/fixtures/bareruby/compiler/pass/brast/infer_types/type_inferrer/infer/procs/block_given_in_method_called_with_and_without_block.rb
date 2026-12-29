class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
end
def m = block_given?
a = m { 1 }
b = m
