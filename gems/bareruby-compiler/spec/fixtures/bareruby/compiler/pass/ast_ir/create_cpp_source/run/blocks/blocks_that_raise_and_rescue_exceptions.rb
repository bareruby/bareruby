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
class Exception
  def initialize = nil
end
class StandardError < Exception
end
class Foo < StandardError
end
def keep(&b) = b
def guard(n)
  return 0 unless block_given?
  begin
    yield(n) + 1
  rescue Foo
    n + 100
  end
end
t = 1
show(guard(1) { |x| Primitive.raise_exception(Foo) if x < 2; x })
show(guard(5) { |x| t = 50; Primitive.raise_exception(Foo) })
show(t)
r = guard(7) do |x|
  Primitive.raise_exception(Foo) if x < 9
  1
rescue Foo
  x + t
end
show(r)
k = keep { 1 }
k = keep { Primitive.raise_exception(Foo) } if 9 < t
show(guard(3, &k))
