class BasicObject
end
class Object < BasicObject
end
class Array
  def length = Primitive.array_length
  def [](index) = Primitive.array_element(index)
  def []=(index, value)
    Primitive.array_store(index, value)
  end
end
a = [1]
b = a
b[1] = nil
c = a[0]
d = a.length
e = (b[2] = 7)
f = [][0]
