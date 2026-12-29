class BasicObject
end
class Object < BasicObject
end
class A
  def self.j = 1
end
class E
  def self.q = super
end
class F < A
  class << self
    undef_method :j
  end
end
class G < F
  def self.j = super
end
q = E.q
r = G.j
s = super(1)
