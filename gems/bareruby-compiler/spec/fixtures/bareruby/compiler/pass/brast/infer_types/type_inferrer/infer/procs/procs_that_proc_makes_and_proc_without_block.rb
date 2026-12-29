class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
a = proc { |x| 0 }
b = proc { |x| 0 }
a.call(1)
b.call(1.5)
d = proc
