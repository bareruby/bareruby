class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Unit
  attr_reader :scale
  def initialize(scale)
    @scale = scale
  end
end
class Reading
  attr_reader :unit
  def initialize(scale)
    @unit = Unit.new(scale)
  end
end
class Sensor
  attr_reader :first, :last
  def poll(count)
    i = 0
    while i < count
      reading = Reading.new(i)
      @first = reading if i < 1
      @last = reading
      i += 1
    end
  end
end
sensor = Sensor.new
sensor.poll(4)
first = sensor.first
last = sensor.last
show(first.unit.scale) if first
show(last.unit.scale) if last
