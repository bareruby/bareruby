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
class Flag
  def once = yield(5)
end
class Node
  attr_reader :value
  attr_reader :rest
  def initialize(value, rest)
    @value = value
    @rest = rest
  end
end
class Holder
  def initialize(node)
    @node = node
  end
  def again(n, &block)
    yield n
    again(n + -1, &block) if 1 < n
    nil
  end
  def print(n)
    again(n) do |v|
      Flag.new.once { |w| show(w + v) }
      node = @node
      show(node.value) if node
      nil
    end
  end
end
def build(count)
  return nil unless 0 < count
  Node.new(count, build(count + -1))
end
Holder.new(build(2)).print(2)
