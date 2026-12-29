class BasicObject
end
class Object < BasicObject
end
class A
  def self.k(a, b = 1) = b
end
class B < A
  def self.k(a, b, c) = super
end
class E < A
  def self.k = super(1, 2, 3)
end
u = B.k(1, 2, 3)
v = E.k
