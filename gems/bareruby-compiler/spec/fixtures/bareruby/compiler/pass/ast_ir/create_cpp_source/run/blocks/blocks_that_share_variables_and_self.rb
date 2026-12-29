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
def one(n) = block_given? ? yield(n) : 0
def two(n) = block_given? ? yield(n) : 0
def three(n) = block_given? ? yield(n) : 0
class Counter
  def scaled(v) = v + 10
  def add(m)
    one(1) do |x|
      m = m + x
      two(2) do |y|
        m = m + scaled(x + y)
        m
      end
    end
    m
  end
end
t = 5
i = 0
while i < 2
  show(three(i) { |x| t = t + x; t })
  i = i + 1
end
show(t)
show(Counter.new.add(4))
