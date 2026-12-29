class BasicObject
end
class Object < BasicObject
end
class Exception
  def initialize(message = nil) = nil
end
class StandardError < Exception
end
class Foo < StandardError
  def code = 1
end
class Bar < StandardError
  def code = "b"
end
def f = Primitive.raise_exception(Foo)
def g = Primitive.raise_exception(Bar)
c = true
begin
  c ? f : g
rescue => e
  x = e.code
  x
  nil
end
