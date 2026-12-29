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
class Led
  attr_reader :pin
  def initialize(number)
    @pin = Pin.new(number)
  end
end
class Blue < Led
  def initialize(number)
    super
  end
end
blue = Blue.new(4)
a = blue.pin.number
