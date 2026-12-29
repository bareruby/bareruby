class BasicObject
end
class Object < BasicObject
end
class Integer
  def add(a, k: 5)
    a
  end
  def level = 2
end
class NilClass
  def add(a, b = 7, k: 1)
    k
  end
  def level = nil
end
def pick(c, v)
  c ? v : nil
end
x = pick(true, 3)
a = x.add(1)
b = x.add(a ? 4 : 5, k: pick(true, 6) ? 7 : 8)
c = pick(false, 3).add(1, k: pick(false, 2) ? 9 : 10, k: 11)
x.add(1)
pick(true, 3).level
d = pick(true, 3).level ? 1 : 2
e = x.add(x = pick(false, 4))
f = pick(true, 2).level.add(6)
