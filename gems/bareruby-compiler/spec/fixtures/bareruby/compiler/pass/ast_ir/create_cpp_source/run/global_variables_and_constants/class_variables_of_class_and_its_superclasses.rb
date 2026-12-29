class BasicObject
end
class Object < BasicObject
end
class Counter
  @@total = 0
  @@last = nil
  def self.total = @@total
  class << self
    def reset = (@@total = 1)
  end
  def self.mark(n)
    @@seen = n
  end
end
class Child < Counter
  @@total = 7
  a = (@@total = 8)
  def self.child_total = @@total
  @@seen = nil
end
class Leaf < Child
  @@seen = 3
end
b = Counter.reset
c = Child.child_total
d = Counter.total
Counter.mark(4)
