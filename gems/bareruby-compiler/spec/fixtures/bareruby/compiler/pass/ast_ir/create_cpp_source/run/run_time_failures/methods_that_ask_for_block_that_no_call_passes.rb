class BasicObject
end
module Kernel
  Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
end
class Object < BasicObject
  include Kernel
end
def ternary(n) = block_given? ? yield(n) : n
def both(n) = block_given? && yield(n)
def either(c) = block_given? || c
def guard(n)
  return n unless block_given?
  yield n
end
def repeat(n)
  yield n while block_given?
  n
end
a = ternary(1)
b = both(2)
c = either(true)
d = guard(3)
e = repeat(4)
f = block_given?
