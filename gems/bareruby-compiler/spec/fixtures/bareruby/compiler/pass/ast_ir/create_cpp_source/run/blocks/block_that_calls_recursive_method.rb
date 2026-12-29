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
def build(count)
  return nil unless 0 < count
  Node.new(count, build(count + -1))
end
def again(count, &block)
  yield count
  again(count + -1, &block) if 1 < count
  nil
end
again(3) do |count|
  list = build(count)
  while list
    show(list.value)
    list = list.rest
  end
  nil
end
