class BasicObject
end
class Object < BasicObject
end
class A
  def self.y = yield(1)
end
class B < A
  def self.y = super { |x| 2.5 }
end
class C < A
  def self.y(&b) = super(&b)
end
class D < A
  def self.y = super(&nil)
end
class E < A
  def self.y = super { |x| break 1.5 }
end
d = B.y
e = C.y { |x| x }
f = D.y { |x| x }
g = E.y
