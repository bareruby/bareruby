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
t = true
l = (t ? ->(x) { x } : nil)
a = B.y(&l)
b = B.y(&1)
