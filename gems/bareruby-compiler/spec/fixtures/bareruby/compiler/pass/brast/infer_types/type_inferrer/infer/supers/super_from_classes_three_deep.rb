class BasicObject
end
class Object < BasicObject
end
class A
  def self.k(a, b = 1) = b
  def self.t = h
  def self.h = 1
  def self.j = 1
end
class B < A
  def self.k(a, b = 2.5) = super
  def self.h = 2.5
  def self.t = super
end
class C < B
  def self.k(a) = super(a)
end
module M
  def j = super()
end
class D < A
  extend M
end
x = B.k(1)
y = C.k(1)
z = D.j
w = B.t
