class BasicObject
end
class Object < BasicObject
end
X = 1
class Foo2
  a = X
  X = 2
  b = X
end
