class BasicObject
end
class Object < BasicObject
end
module Config
end
def bump(n)
  @count = n
end
def count = @count
def add(a, b) = b
@count = 1
@switch = true
@switch_ = 2.5
@kind = Config
@none = nil
a = count
b = bump(4)
c = (@rate = 2.5)
d = @unset
e = @switch ? 1 : 2
f = @kind || nil
g = add(@count, bump(5))
