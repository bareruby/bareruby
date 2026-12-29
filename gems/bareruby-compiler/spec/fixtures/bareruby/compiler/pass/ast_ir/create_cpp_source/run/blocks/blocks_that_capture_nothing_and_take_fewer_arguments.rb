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
def count(v)
  show(v)
  v
end
def twice(n)
  return 0 unless block_given?
  a = yield(count(n), count(8))
  yield(a) + 1
end
def pass(n)
  yield n if block_given?
  nil
end
show(twice(3) { |x| x + 1 })
pass(1) { |x| nil }
