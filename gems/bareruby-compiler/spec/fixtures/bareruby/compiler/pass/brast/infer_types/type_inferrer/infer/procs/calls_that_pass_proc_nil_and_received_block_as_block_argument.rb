class BasicObject
end
class Object < BasicObject
end
class Object
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
end
class Integer
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
end
def twice = (yield 1; yield 2)
def each_twice(&block) = twice(&block)
f = proc { |x| x * 1.5 }
v = twice(&f)
w = twice(&nil)
e = each_twice { |x| x + 1 }
c = proc(&f)
