class BasicObject
end
class Object < BasicObject
end
class Integer
  def add(a) = a
  def big = 2.5
  def flag = false
  def none = nil
end
class Bool
  def to_i = 1
end
class Foo
  def self.size = 5
end
def pick(c, v)
  c ? v : nil
end
def last(c)
  pick(c, 3)&.add(pick(true, 4) ? 5 : 6)
end
x = pick(true, 0)
a = x&.add(1)
b = pick(false, 3)&.big
c = pick(true, 3)&.flag&.to_i
d = pick(true, Foo)&.size
e = nil&.add(pick(true, 4) ? 5 : 6)
f = 4&.add(2)
g = x&.none
x&.add(3)
pick(true, 3)&.add(4)
h = x&.flag ? 1 : 2
i = last(false)
