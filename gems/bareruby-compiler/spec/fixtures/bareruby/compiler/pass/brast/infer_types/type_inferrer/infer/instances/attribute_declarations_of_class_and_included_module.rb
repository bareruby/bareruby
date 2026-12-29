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
module M
  attr_reader :v
  def setv = (@v = 1)
end
class Foo
  include M
  attr_accessor :x
  attr_reader :y
end
f = Foo.new
f.x = 1
r = f.x
s = f.y
f.setv
u = f.v
