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
class Node
  attr_reader :number, :following
  def initialize(number, following)
    @number = number
    @following = following
  end
end
head = nil
i = 0
while i < 5
  head = Node.new(i, head)
  i += 1
end
sum = 0
while head
  sum += head.number
  head = head.following
end
show(sum)
