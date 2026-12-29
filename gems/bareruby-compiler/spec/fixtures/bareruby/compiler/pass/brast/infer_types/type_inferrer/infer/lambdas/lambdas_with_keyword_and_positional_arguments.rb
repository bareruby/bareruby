class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :lambda, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
l = ->(x, k:) { k }
i = l.call(1, k: 2)
j = l.call(1)
m = lambda { |x, k: 1| k }
n = m.call(1)
o = m.call(1, 2)
