class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
end
f = proc { break 1 }
