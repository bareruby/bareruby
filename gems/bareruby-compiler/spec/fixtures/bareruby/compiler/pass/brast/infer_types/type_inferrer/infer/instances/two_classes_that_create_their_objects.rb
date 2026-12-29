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
  def initialize(a, b:)
  end
end
class Bar
end
f = Foo.new(1, b: 2.5)
b = Bar.new
