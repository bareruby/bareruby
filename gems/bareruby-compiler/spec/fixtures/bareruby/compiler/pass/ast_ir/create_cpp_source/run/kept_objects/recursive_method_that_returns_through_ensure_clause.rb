class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class NoMethodError
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
end
class Node
  attr_reader :value
  attr_reader :rest
  def initialize(value, rest)
    @value = value
    @rest = rest
  end
end
def build(count)
  begin
    return nil if count < 1
    return Node.new(count, build(count + -1))
  ensure
    show(count + 10)
  end
end
list = build(3)
while list
  show(list.value)
  list = list.rest
end
