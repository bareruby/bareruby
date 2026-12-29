class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :*, function: :mul_int, returns: Int, parameters: { other: Int }
  Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
  def times
    i = 0
    while i < self
      yield i
      i += 1
    end
    self
  end
  def apply = yield(self)
end
a = 3.times { |i| i * 2 }
b = 2.apply { |x| x * 1.5 }
c = 4.apply { |x| x + 1 }
