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
c = 1
g = proc { c }
c = nil
h = g.call
d = nil
k = proc { d = 2.5 }
d = nil
k.call
e = d
