class BasicObject
end
class Object < BasicObject
end
class Array
  def [](index) = Primitive.array_element(index)
end
a = [1, 2]
b = a[-1]
c = [2.5, nil][0]
d = [true][5]
e = [[1], nil][0]
f = [nil][0]
g = [][0]
h = [Object][0]
