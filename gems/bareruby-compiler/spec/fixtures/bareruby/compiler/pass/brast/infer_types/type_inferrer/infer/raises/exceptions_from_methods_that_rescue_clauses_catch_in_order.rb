class BasicObject
end
class Object < BasicObject
end
class Exception
  def initialize(message = nil) = nil
end
class StandardError < Exception
end
class ArgumentError < StandardError
end
class TypeError < StandardError
end
class Bar < StandardError
end
class Foo < Exception
end
def f = Primitive.raise_exception(ArgumentError)
def g = Primitive.raise_exception(TypeError)
def h = Primitive.raise_exception(Bar)
c = true
begin
  if c
    f
  elsif c
    g
  else
    h
  end
rescue ArgumentError => e
  e; nil
rescue StandardError, Foo => e
  e; nil
rescue Foo
  2
end
