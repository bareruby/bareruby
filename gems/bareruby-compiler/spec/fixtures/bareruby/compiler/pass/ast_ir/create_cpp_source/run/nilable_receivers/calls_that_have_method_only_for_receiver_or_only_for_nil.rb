class BasicObject
end
class Object < BasicObject
end
class Integer
  def twice = 6
  def flag = true
end
class NilClass
  def add(a) = a
end
class Foo
  def self.size = 5
end
def pick(c, v)
  c ? v : nil
end
def flagged(c)
  pick(c, 3).flag
end
a = pick(true, 3).twice
b = pick(false, 3).add(4)
x = pick(true, 7)
x.twice
c = pick(true, Foo).size
d = flagged(true)
