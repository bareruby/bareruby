class BasicObject
end
class Object < BasicObject
end
class Foo
end
module Bar
end
class Outer
  def self.foo = Foo
  a = foo
  Foo = nil
end
def foo = Foo
b = foo
Foo = nil
c = foo
d = Foo ? 1 : 2
Foo ||= b
Foo &&= nil
e = (Foo = b)
Bar = nil
f = Bar ? 1 : 2
