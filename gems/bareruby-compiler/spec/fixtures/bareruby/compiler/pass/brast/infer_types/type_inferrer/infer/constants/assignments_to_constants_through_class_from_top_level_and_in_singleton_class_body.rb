class BasicObject
end
class Object < BasicObject
end
class Foo
end
Foo::Y = 1.5
z = Foo::Y
::Z = 1
w = Z
class Foo
  class << self
    C = 1
    def c = C
  end
end
k = Foo.c
