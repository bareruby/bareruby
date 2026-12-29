class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Pin
  attr_reader :number
  def initialize(number, on)
    @number = number
    @on = on
  end
  def on? = @on
end
def last(a, b) = b
a = last(Pin.new(1, true).number, Pin.new(2, true).number)
b = case
    when (pin = Pin.new(3, false)).on? then 1
    when pin.number then 2
    end
