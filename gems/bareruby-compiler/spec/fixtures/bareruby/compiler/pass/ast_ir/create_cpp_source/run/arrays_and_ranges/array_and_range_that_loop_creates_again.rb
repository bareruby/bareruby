class BasicObject
end
class Object < BasicObject
end
class Array
  def [](index) = Primitive.array_element(index)
end
class Range
  attr_reader :begin, :end
end
list = [1, 2]
range = 1..2
i = true
while i
  list = [list[1], list[0]]
  range = range.end..range.begin
  i = false
end
a = list[0]
b = range.begin
