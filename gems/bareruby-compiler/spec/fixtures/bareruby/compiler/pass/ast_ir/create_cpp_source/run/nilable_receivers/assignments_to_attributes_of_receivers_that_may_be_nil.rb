class BasicObject
end
class Object < BasicObject
end
class Integer
  def level = 1
  def level=(v)
    nil
  end
end
class NilClass
  def level=(v)
    false
  end
end
def pick(c, v)
  c ? v : nil
end
x = pick(true, 3)
a = (x.level = 1)
b = (pick(false, 3).level = pick(true, 4) ? 5 : 6)
x.level = 2
c = (x&.level = 7)
d = (pick(false, 3)&.level = pick(true, 4) ? 5 : 6)
x&.level = 8
e = (x&.level ||= 9)
f = (x&.level &&= 10)
