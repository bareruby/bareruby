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
class E2 < StandardError
end
class E3 < StandardError
end
def f(c)
  begin
    Primitive.raise_exception(E3) if c
    f(c)
    Primitive.raise_exception(E2)
  rescue E2, E3 => e
    e; nil
  end
  Primitive.raise_exception(E1)
end
f(true)
begin
  f(true)
  Primitive.raise_exception(E2)
rescue E2 => e
  e; nil
end
def g(c)
  begin
    g(c)
    Primitive.raise_exception(E2)
  rescue E2 => e
    e; nil
  end
  Primitive.raise_exception(E1)
end
g(true)
