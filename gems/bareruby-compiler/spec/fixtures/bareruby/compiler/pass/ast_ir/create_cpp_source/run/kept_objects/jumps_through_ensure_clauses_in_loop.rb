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
list = nil
index = 0
while true
  index = index + 1
  begin
    list = Node.new(index, list)
    next if index < 2
    break if index == 4
  ensure
    show(index == 2 || index == 3 ? index + 10 : list.value)
  end
end
while list
  show(list.value)
  list = list.rest
end
