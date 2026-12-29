class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Pin
  attr_reader :number
  def initialize(number)
    @number = number
  end
end
class NilClass
  def number = 9
end
def pick(c)
  pin = Pin.new(7)
  pin = nil if c
  pin&.number
end
def maybe(pin, c) = c ? pin : nil
def set?(pin) = pin ? true : false
pin = Pin.new(3)
some = maybe(pin, true)
a = pick(true)
b = set?(some)
c = some.number
d = (some || pin).number
some = pin
e = some.number
