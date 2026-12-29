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
  Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
end
class Node
  attr_accessor :number, :following
  def initialize(number)
    @number = number
    @following = nil
  end
end
def build(count)
  return if count == 0
  node = Node.new(count)
  node.following = build(count - 1)
  node
end
def total(node)
  sum = 0
  while node
    sum += node.number
    node = node.following
  end
  sum
end
show(total(build(4)))
