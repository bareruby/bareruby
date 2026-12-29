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
class E < StandardError
end
class Strict < StandardError
  def initialize = nil
end
class RuntimeError < StandardError
end
class TypeError < StandardError
end
c = true
x = c ? E.new : nil
k = c ? E : nil
s = c ? "m" : nil
begin
  Primitive.raise_exception(x)
rescue => e
  e; nil
end
begin
  Primitive.raise_exception(k)
rescue => e
  e; nil
end
begin
  Primitive.raise_exception(s)
rescue => e
  e; nil
end
begin
  Primitive.raise_exception(Strict, "m")
rescue => e
  e; nil
end
