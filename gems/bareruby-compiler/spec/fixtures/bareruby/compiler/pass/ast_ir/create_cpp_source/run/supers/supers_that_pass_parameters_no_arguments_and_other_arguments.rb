class BasicObject
end
class Object < BasicObject
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Base
  def initialize(n)
    @n = n
  end
  def size(a = 7, k: 8) = a
end
class Bare < Base
  def size(a = 2, k: 3)
    a = 4
    super
  end
end
class Empty < Bare
  def size(a, k:) = super()
end
class Explicit < Empty
  def initialize(n, m)
    super(m)
    @m = n
  end
  def size(a, k:) = super(k, k: a)
end
x = Explicit.new(1, 2.5).size(5, k: 6)
