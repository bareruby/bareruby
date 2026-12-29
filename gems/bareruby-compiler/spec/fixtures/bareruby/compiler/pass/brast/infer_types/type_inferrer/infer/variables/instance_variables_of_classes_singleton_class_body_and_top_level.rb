class BasicObject
end
class Object < BasicObject
end
class Foo
  @count = 0
  def self.set(v) = (@a = v)
  def self.get = @a
  def self.count = @count
  def self.b = @b
  class << self
    @x = 1.5
  end
end
class Bar < Foo
end
@top = 1
Foo.set(1)
Bar.set(2.5)
x = Foo.get
y = Bar.get
n = Foo.count
m = Bar.count
z = Foo.b
