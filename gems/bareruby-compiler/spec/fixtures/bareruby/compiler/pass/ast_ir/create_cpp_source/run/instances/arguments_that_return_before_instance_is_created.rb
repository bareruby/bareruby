class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
  def maybe(n, c) = Primitive.new_instance(c ? (return nil) : n)
  def copy(pin) = Primitive.new_instance((nil || (return pin)))
end
class Pin
  attr_reader :number
  def initialize(number)
    @number = number
  end
end
def pick(c)
  pin = Pin.new(if c then return 1 else 2 end)
  pin.number
end
a = pick(true)
b = Pin.maybe(5, false)
c = Pin.copy(Pin.new(3)).number
