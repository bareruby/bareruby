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
def call(n, &b) = b ? yield(n) : -1
def through(n, &) = call(n, &)
def swap(n, &b)
  b = nil if n < 1
  m = yield(n)
  b ? m : m + 20
end
def keep(&b) = b
show(through(1) { |x| x + 5 })
show(swap(0) { |x| x + 6 })
k = keep { |x| x + 7 }
show(call(1 + 2, &k))
k = nil if 0 < 1
show(call(1, &k))
