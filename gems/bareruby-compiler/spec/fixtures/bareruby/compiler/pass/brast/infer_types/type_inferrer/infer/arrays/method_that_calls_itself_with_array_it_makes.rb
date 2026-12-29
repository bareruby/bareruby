class BasicObject
end
class Object < BasicObject
end
class Integer
  def ==(other) = true
  def -(other) = self
end
def r(n, a) = n == 0 ? a : r(n - 1, [1])
x = r(3, [2])
