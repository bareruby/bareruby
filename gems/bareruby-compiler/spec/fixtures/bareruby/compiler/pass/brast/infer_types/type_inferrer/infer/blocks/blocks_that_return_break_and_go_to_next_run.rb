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
  def apply = yield(self)
end
def first = 5.times { |i| return nil if i == 2 }
f = first
v = 5.times { |i| break if i == 2 }
u = 2.apply { |x| next if x == 2; 8 }
s = nil
3.times { |i| s = i; break }
t = s
n = nil
3.times { |i| n = i; next }
o = n
