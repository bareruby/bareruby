class BasicObject
  def initialize = nil
end
class Object < BasicObject
end
class Exception
end
class StandardError < Exception
end
class E1 < StandardError
end
def f = Primitive.raise_exception(E1)
c = true
x = nil
r = begin
  y = 1
  if c
    f
  end
  x = 2
  "body"
rescue E1
  x
  y
else
  x
end
x
s = begin
  f
rescue E1
  1
else
  2.5
end
