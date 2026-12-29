class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class Class
  def new(...)
    Primitive.new_instance(...)
  end
end
class Exception
  def initialize(message = nil) = nil
end
class StandardError < Exception
end
class RuntimeError < StandardError
end
class Foo < StandardError
end
def r0 = Primitive.raise_exception
def r1 = Primitive.raise_exception("x")
def r2 = Primitive.raise_exception(Foo)
def r3 = Primitive.raise_exception(Foo, "x")
def r4(e) = Primitive.raise_exception(e)
def r5 = Primitive.raise_exception(1)
r0
r1
r2
r3
r4(Foo.new)
r5
