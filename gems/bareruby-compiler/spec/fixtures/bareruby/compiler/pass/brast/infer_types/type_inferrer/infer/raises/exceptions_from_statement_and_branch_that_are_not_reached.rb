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
def f = Primitive.raise_exception(E1)
def g = Primitive.raise_exception(E2)
begin
  f
  g
rescue E1 => e
  e; nil
rescue E2 => e
  e; nil
end
begin
  if false
    g
  end
rescue E2 => e
  e; nil
end
