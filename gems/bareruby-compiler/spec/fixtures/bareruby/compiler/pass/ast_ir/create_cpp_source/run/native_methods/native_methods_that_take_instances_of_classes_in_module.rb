class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Bus
  def initialize(id)
    @id = id
  end
end
module Board
  class Pin
    Primitive.native_def :raise_level, function: :raise_level, returns: nil, parameters: { self: Pin, by: Int }
    Primitive.native_def :sum, function: :sum, returns: Int, parameters: { self: Pin, other: Pin }
    Primitive.native_def :sum, function: :sum_nil, returns: Int, parameters: { self: Pin, other: nil }
    Primitive.native_def :peer, function: :peer, returns: Pin, parameters: { self: Pin }
    def initialize(level, bus)
      @level = level
      @bus = bus
      @switch = nil
    end

    def level = @level
  end
end
def maybe(pin, c) = c ? pin : nil
pin = Board::Pin.new(3, Bus.new(1))
pin.raise_level(4)
show(pin.level)
show(pin.sum(Board::Pin.new(5, Bus.new(2))))
show(pin.sum(maybe(pin, true)))
show(pin.sum(maybe(pin, false)))
