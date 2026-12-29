class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Pin
  Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Pin, a: Int, b: Int }
  Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { self: Pin, a: Int, b: nil }
  Primitive.native_def :far, function: :far, returns: Int, parameters: { a: Int64 }
  def initialize(level)
    @level = level
  end
end
class Led < Pin
  def add(a, b) = super
  def far(a) = super(a)
end
def maybe(c) = c ? 4 : nil
def total(sum) = show(sum ? 1 : 2)
led = Led.new(3)
total(led.add(1, maybe(true)))
total(led.add(1, maybe(false)))
show(led.far(5))
