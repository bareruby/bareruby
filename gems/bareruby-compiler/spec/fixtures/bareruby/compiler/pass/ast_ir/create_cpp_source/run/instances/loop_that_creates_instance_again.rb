class BasicObject
end
class Object < BasicObject
end
class Integer
  def same = self
end
class Class
  def make(pin) = Primitive.new_instance(pin.number)
end
class Pin
  attr_reader :mark
  attr_writer :mark
  def initialize(number)
    @number = number
  end
  def number = @number || 4
end
module Source
  def self.number = 6
end
pin = Pin.make(Source)
a = true
b = true
while a
  a = b
  b = false
  pin = Pin.make(pin)
  c = pin.mark
  pin.mark = 1
end
d = pin.number
