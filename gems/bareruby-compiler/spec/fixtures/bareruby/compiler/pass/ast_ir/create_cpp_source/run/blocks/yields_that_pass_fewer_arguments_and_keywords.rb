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
def one(n) = block_given? ? yield(n) + yield(n, 2, 3) : 0
def two(n) = block_given? ? yield(n) : 0
def three(n) = block_given? ? yield(n) : 0
def pair(n) = block_given? ? yield(n, n + 1) : 0
def keys(n) = block_given? ? yield(n, k: n + 1) : 0
show(one(1) { |a, b = (a + 10), c| c ? 100 : a + b })
show(two(2) { |a, b = 5| three(a) { |x| b = b + x }; b })
show(pair(1) { |a, b = 100, c| a + b + c })
show(keys(3) { |a, j: 20, k: 30| a + j + k })
