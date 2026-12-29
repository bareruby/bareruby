class BasicObject
end
class Object < BasicObject
end
class Foo
  def self.make = 1
  def self.twice(n) = make
  def self.me = self
  class << self
    def pick(n, k) = k
  end
  a = make
end
module Util
  def self.flag? = true
end
def pass(k) = k
b = Foo.twice(3)
c = Foo
d = c.make
e = d ? Foo : nil
f = Util.flag?
g = Foo.pick(b, c)
h = Foo ? 1 : 2
i = Foo.me.make
j = pass(e)
k = e ? 1 : 2
l = Foo.me && 5
m = e || nil
