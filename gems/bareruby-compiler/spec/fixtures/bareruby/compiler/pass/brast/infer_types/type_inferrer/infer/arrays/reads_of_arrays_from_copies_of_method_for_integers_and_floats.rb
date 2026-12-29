class BasicObject
end
class Object < BasicObject
end
class Array
  def [](index) = Primitive.array_element(index)
end
def pair(x, y) = [x, y]
p = pair(1, 2)
q = pair(1.5, 2.5)
r = p[0]
s = q[0]
