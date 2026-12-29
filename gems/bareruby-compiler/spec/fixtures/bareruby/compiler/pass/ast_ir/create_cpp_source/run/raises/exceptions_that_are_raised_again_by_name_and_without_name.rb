class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Exception
end
class StandardError < Exception
end
class Boom < StandardError
  def initialize
    @code = 4
  end
  def add(value) = @code = value
  def code = @code || 0
end
def again = Primitive.raise_exception
def named
  Primitive.raise_exception(Boom)
rescue Boom => e
  show(e.code)
  e.add(5)
  Primitive.raise_exception(e)
end
def unnamed
  named
rescue Boom => e
  show(e.code)
  e.add(6)
  Primitive.raise_exception
end
def outer
  unnamed
rescue Boom => e
  show(e.code)
  e.add(7)
  again
end
def made
  boom = Boom.new
  boom.add(5)
  Primitive.raise_exception(boom)
end
x = begin
  outer
rescue Boom => e
  e.code
end
show(x)
y = begin
  made
rescue Boom => e
  e.code
end
show(y)
