class BasicObject
end
class Object < BasicObject
end
class Foo
  @@a = 1
  def self.a = @@a
end
class Bar < Foo
  def self.set(v) = (@@a = v)
  def self.b = @@a
  def self.own = (@@b = 2)
end
Bar.set(3)
v = Foo.a
w = Bar.b
Bar.own
