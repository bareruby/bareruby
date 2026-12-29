class BasicObject
end
class Object < BasicObject
end
class Foo
  A = 1
end
def foo(c) = c ? Foo : nil
a = foo(true)::A
foo(true)::B = 2
b = Foo::B
