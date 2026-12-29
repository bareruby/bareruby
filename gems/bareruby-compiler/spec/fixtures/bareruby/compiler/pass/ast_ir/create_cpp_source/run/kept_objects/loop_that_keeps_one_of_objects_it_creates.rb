class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Reading
  attr_reader :value
  def initialize(value)
    @value = value
  end
end
def at(i) = i < 2 ? i : 11 - i
i = 0
max = nil
while i < 5
  reading = Reading.new(at(i))
  if max
    max = reading if max.value < reading.value
  else
    max = reading
  end
  i += 1
end
show(max.value) if max
