class BasicObject
end
class Object < BasicObject
end
class Integer
  def h(n) = 1
  def x=(p, q)
  end
end
class NilClass
  def h = 2.5
end
t = true
x = (t ? 1 : nil)
y = x.h(1)
z = x.h
a = x.h(1, 2)
b = x&.h(1, 2)
c = (1.x = 2)
