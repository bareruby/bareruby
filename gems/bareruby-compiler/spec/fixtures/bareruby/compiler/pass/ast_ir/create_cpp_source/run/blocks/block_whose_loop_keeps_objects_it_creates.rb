class BasicObject
  def initialize = nil
end
module Kernel
  Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Object < BasicObject
  include Kernel
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Node
  attr_reader :value
  attr_reader :rest
  def initialize(value, rest)
    @value = value
    @rest = rest
  end
end
def again(count, &block)
  yield count
  again(count + -1, &block) if 1 < count
  nil
end
again(2) do |count|
  list = nil
  index = 0
  while index < 3
    list = Node.new(index + count, list)
    index = index + 1
  end
  while list
    show(list.value)
    list = list.rest
  end
  nil
end
