class BasicObject
end
class Object < BasicObject
end
module First
  def tag(n) = n
end
module Second
  def tag(n) = super(2)
end
class Kit
  extend First
  extend Second
  def self.tag(n) = super
end
class Integer
  include First
  include Second
  def tag(n) = super
end
class NilClass
  include First
  def tag(n) = super
end
a = Kit.tag(1)
b = 3.tag(4)
c = nil.tag(5)
