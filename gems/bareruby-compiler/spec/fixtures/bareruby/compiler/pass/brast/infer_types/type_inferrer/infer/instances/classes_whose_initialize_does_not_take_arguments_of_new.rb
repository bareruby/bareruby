class BasicObject
  def initialize; end
end
class Object < BasicObject
end
class Class
  def new(...)
    Primitive.new_instance(...)
  end
end
class Foo
  def initialize(a) = nil
end
f = Foo.new
g = Foo.new(1)
class Bar
end
h = Bar.new(1)
