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
def one(v) = block_given? ? yield(v) : 0
def two(v) = block_given? ? yield(v) : 0
v = nil
show(one(v) { |a = 7, b = 8| a ? a + b : b })
v = [5] if two([1, 2]) { |a, b = 5, c| c ? c + b : 0 } < 8
show(one(v) { |a = 7, b = 8| a ? a + b : b })
