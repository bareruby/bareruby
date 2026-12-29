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
class Pin
  def initialize(number)
    @number = number
  end
  def number = @number || 0
end
class Boom < StandardError
  def initialize
    @pin = Pin.new(6)
  end
  def pin = @pin
end
def inner = Primitive.raise_exception(Boom)
def middle(a)
  inner if a
  1
end
def outer
  middle(true)
rescue Boom => e
  pin = e.pin
  pin ? pin.number : 0
end
show(outer)
show(outer)
