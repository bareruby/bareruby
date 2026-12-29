class BasicObject
end
class Object < BasicObject
end
class Integer
  def add(a) = a
  def level=(v)
    true
  end
end
class NilClass
  def add(a) = a
end
def pick(c, v)
  c ? v : nil
end
def both(c, d)
  x = pick(c, 3).add(d ? (return 1) : 2)
  x
end
def safe(c, d)
  x = pick(c, 3)&.add(d ? (return 1) : 2)
  x
end
def receiver(c, d)
  (c ? (d ? (return 1) : 2) : nil)&.add(3)
end
def assign(c, d)
  pick(c, 3)&.level = (d ? (return 1) : 2)
end
def never(d)
  x = nil&.add(d ? (return 1) : 2)
  x ? 3 : 4
end
a = both(true, true)
b = both(false, false)
c = safe(true, true)
d = safe(false, true)
e = receiver(true, true)
f = receiver(false, true)
g = assign(true, false)
h = assign(false, true)
i = never(true)
