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
  def setv = (@v = 1.5)
  def getv = @v
end
class Foo
  include M
  def initialize
    @c = 0
  end
  def inc = (@c += 1)
  def fill = (@d ||= 2)
end
class Integer
  def +(o) = o
end
f = Foo.new
r = f.inc
s = f.fill
f.setv
u = f.getv
