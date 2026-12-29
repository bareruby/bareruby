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
  attr_reader :number, :following
  def initialize(number, following)
    @number = number
    @following = following
  end
end
class List
  attr_accessor :head
  def initialize = @head = nil
  def fill(count)
    return if count == 0
    @head = Node.new(count, @head)
    fill(count - 1)
  end
end
def remember(count)
  $latest = Node.new(count, $latest)
  count == 0 ? 0 : remember(count - 1)
end
def drain(list, count)
  list.head = Node.new(count, list.head)
  drain(list, count - 1) unless count == 0
  list = List.new
  list.head = nil
end
def total(node)
  sum = 0
  while node
    sum += node.number
    node = node.following
  end
  sum
end
list = List.new
list.fill(3)
show(total(list.head))
remember(4)
remember(1)
show(total($latest))
drain(list, 2)
show(total(list.head))
