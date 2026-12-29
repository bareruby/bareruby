class BasicObject
end
class Object < BasicObject
end
class Integer
  def me = self
  def pick(n) = n
  def again = pick(me)
end
class Float
  def me = self
end
class NilClass
  def none? = true
end
a = 5.me
b = a.again
c = 2.5.me
d = nil.none?
