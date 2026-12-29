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
def count(n)
  show(n)
  n + 1
end
def pick(n) = block_given? ? yield(n, count(n)) : 0
def once(n)
  yield n if block_given?
  nil
end
t = 1
show(pick(1) { |a, b| b + t })
show(pick(2) { |a, b| 7 })
show(pick(3) { |a, b| b = nil if a < 9; b ? 1 : a })
once(4) { |a| t = a; nil }
once(5) { |a| nil }
show(t)
