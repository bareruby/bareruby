class BasicObject
  def initialize
  end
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
    @switch = true
  end
  def on? = @switch
  def label = on?
end
module Board
  class Led
    attr_reader :level
    attr_writer :level
  end
end
pin = Pin.new(4)
led = Board::Led.new
a = pin.number
b = led.level
led.level = 7
c = led.level
d = pin.label
