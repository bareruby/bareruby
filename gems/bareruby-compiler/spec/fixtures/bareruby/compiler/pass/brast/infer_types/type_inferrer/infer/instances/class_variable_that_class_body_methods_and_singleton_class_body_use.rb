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
class Integer
  def +(o) = o
end
class Foo
  @@a = 1
  def self.a = @@a
  def get = @@a
  def self.inc = (@@a += 1)
  class << self
    @@s = 1.5
    def s = @@s
  end
end
x = Foo.a
y = Foo.new.get
Foo.inc
z = Foo.s
