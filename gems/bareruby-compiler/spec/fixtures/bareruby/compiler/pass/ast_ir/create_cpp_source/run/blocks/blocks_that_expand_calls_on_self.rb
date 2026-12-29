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
def each_two
  yield 1
  yield 2
end
def again(n, &block)
  yield n
  again(n + -1, &block) if 1 < n
  nil
end
def add(n) = again(n) { |v| each_two { |w| show(w + v) } }
add(2)
again(1) { |v| each_two { |w| show(w + v) } }
