class BasicObject
  def initialize = nil
end
module Kernel
  Primitive.builtin_def :proc, returns: Proc, parameters: {}
  Primitive.builtin_def :lambda, returns: Proc, parameters: {}
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Object < BasicObject
  include Kernel
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Proc
  def call(...) = Primitive.proc_call(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
t = 1
f = proc do |x|
  t = t + x
  t
end
g = lambda { |x| x + 1 }
proc { 9 }
f.call(2)
show(f.call(3))
show(t)
show(g.call(f.call(4)))
