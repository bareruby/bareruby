class BasicObject
end
class Object < BasicObject
end
class Array
  def length = Primitive.array_length
  def ends = [Primitive.array_element(0), Primitive.array_element(-1), length].length
end
a = [1, 2].ends
