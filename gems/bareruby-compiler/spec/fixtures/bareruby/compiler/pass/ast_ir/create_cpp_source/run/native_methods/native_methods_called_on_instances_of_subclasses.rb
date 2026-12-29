class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
module Named
  def name=(number)
    @name = number
  end
end
module Board
  class Pin
    include Named
    Primitive.native_def :sum, function: :sum, returns: Int, parameters: { self: Pin, other: Pin }
    def initialize(number)
      @number = number
    end
  end
end
class Led < Board::Pin
  Primitive.native_def :level, function: :level, returns: Int, parameters: { self: Led }
  def level=(level)
    @level = level
  end
end
class Red < Led
  def pair=(pair)
    @number = 5
    @pair = pair
  end
end
red = Red.new(3)
red.name = 40
red.level = 600
red.pair = Led.new(7)
show(red.sum(Board::Pin.new(1000)))
show(red.level)
