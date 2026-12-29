class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
def two = yield(1, 2)
k = ->(a, b = 2) { a + b }
p1 = k.call(1)
p2 = k.call(1, 3)
p3 = k.call(1.5, 2, 3)
q = two(&->(a) { a })
r = two { |a| a }
