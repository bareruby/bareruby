class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
end
class Object
  def keep(&block) = block
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
f = keep { |x| x * 1.5 }
t = f.call(2)
g = keep { |x| x }
g.call(1)
h = g.call(nil)
