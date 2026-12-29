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
  def mset(v) = (@@m = v)
  def mget = @@m
end
class C
  include M
end
class D
  include M
end
C.new.mset(1)
D.new.mset(2)
v = D.new.mget
