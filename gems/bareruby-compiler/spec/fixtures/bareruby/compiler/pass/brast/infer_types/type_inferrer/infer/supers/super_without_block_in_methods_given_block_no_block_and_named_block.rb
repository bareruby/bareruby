class BasicObject
end
class Object < BasicObject
end
class A
  def self.y = yield(1)
end
class B < A
  def self.y = super
end
class C < A
  def self.y(&b) = (b = nil; super)
end
a = B.y { |x| x }
b = B.y
c = C.y { |x| 2.5 }
