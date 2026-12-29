class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Array
  def length = Primitive.array_length
end
class Pin
  def initialize(number)
    @number = number
  end
end
a = [1, 2, 3]
b = a.length
c = [1, nil]
d = []
e = [nil, nil].length
f = [[1.5], [2.5, 3.5]]
g = [Pin.new(1), nil]
h = [true, nil]
