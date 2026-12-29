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
module Board
  class Led
    def initialize(pin)
      @pin = pin
    end
    def number = @pin&.number
  end
end
class Counter
  @count = 6
  def self.count = @count
end
def pick(c)
  led = Board::Led.new(Pin.new(7))
  led = nil if c
  led&.number
end
@top = 5
a = Pin.new(4).number
b = pick(true)
c = pick(false)
d = Counter.count
