class BasicObject
end
class Object < BasicObject
end
class Array
  def length = Primitive.array_length
end
class Range
  attr_reader :end
end
def pair(n) = [n, 2]
def span(n) = 1..n
def last(done)
  return [7] if done
  last(true)
end
a = pair(3)
b = pair(4)
c = a.length
d = b.length
e = span(9).end
f = last(false).length
