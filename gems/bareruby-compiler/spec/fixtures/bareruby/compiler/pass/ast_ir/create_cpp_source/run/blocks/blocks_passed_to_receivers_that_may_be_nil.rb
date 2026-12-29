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
class A
  def m(n) = block_given? ? yield(n) : -1
end
class NilClass
  def m(n) = block_given? ? yield(n) + 100 : -2
end
def keep(&b) = b
t = 1
i = 0
while i < 2
  a = A.new
  a = nil if 0 < i
  k = keep { |x| x + 5 }
  k = nil if i < 1
  show(a.m(i + 1) { |x| t = t + x; t })
  show(a.m(3, &k))
  i = i + 1
end
show(a&.m(4) { |x| 0 } || 9)
