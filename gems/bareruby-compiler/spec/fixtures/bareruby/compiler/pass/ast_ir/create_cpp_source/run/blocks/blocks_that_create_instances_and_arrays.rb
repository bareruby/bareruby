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
class Array
  def length = Primitive.array_length
end
class P
  def initialize(n)
    @n = n
  end
  def n = @n
end
def make(n) = block_given? ? yield(n) : P.new(0)
def list(n) = block_given? ? yield(n) : [0]
def again(n)
  yield n if block_given?
  nil
end
show(make(5) { |x| P.new(x + 1) }.n)
q = nil
again(3) do |x|
  again(4) do |y|
    q = P.new(x + y)
    nil
  end
end
show(q ? q.n : 0)
a = list(8) { |x| [x, x, x] }
show(a.length)
