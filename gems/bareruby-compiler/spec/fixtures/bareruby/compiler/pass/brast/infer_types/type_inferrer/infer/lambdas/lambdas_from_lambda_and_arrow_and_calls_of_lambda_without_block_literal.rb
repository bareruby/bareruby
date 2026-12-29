class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
  Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
end
class Object
  Primitive.builtin_def :lambda, returns: Proc, parameters: {}
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
l = lambda { |x| x + 1 }
c = l.call(1)
f = ->(y) { y * 1.5 }
d = f.call(2)
n = lambda
g = lambda(&l)
e = 1
h = -> { e }
e = nil
i = h.call
