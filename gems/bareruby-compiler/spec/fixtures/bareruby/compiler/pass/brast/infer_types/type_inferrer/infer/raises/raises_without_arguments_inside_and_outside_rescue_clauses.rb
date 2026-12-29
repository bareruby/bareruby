class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class Exception
end
class StandardError < Exception
end
class RuntimeError < StandardError
end
class E1 < StandardError
end
def f = Primitive.raise_exception(E1)
def again = Primitive.raise_exception
def guarded
  begin
    Primitive.raise_exception
  rescue E1 => e
    e
  end
end
c = true
begin
  begin
    f
  rescue E1
    if c
      Primitive.raise_exception
    else
      again
    end
  end
rescue E1 => e
  e; nil
rescue RuntimeError => e
  e; nil
end
begin
  Primitive.raise_exception
rescue RuntimeError => e
  e; nil
end
begin
  guarded
rescue RuntimeError => e
  e; nil
end
