class BasicObject
end
class Object < BasicObject
end
class Array
  def [](index) = Primitive.array_element(index)
end
class Range
  attr_reader :end
end
def pick(n, c)
  list = [n, (c ? (return 7) : 8), n]
  list[1]
end
def last(n, c)
  range = n..(return 5 if c; 4)
  range.end
end
def never(n)
  [n, (nil || (return 6); n), n]
  0
end
a = pick(1, true)
b = pick(1, false)
c = last(1, true)
d = last(1, false)
e = never(1)
