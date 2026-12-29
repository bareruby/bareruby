class BasicObject
end
class Object < BasicObject
end
class A
  def self.f(a, k: 1) = k
end
class B < A
  def self.f(...) = super
end
class C < A
  def self.f(...) = super(...)
end
f = B.f(1, k: 2.5)
g = C.f(1)
