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
pr = proc { |x, k: 1| k }
f = pr.call(1, k: nil)
g = pr.call(1)
h = pr.call(1, j: 2)
