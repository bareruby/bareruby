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
class B < A
  def m(n)
    show(super)
    super(n + 1) { |x| x + 100 }
  end
end
class C < A
  def m(n, &b)
    b = nil
    again(5) { |x| show(super(n + x)) }
    super(n, &b)
  end
  def again(n)
    yield n if block_given?
    nil
  end
end
show(B.new.m(1) { |x| x + 10 })
show(C.new.m(3) { |x| x + 20 })
