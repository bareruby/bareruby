class BasicObject
end
class Object < BasicObject
end
class Integer
  Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
  Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
  Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
  def times
    i = 0
    while i < self
      yield i
      i += 1
    end
    self
  end
end
x = nil
3.times { |i| y = x; x = i }
w = x
