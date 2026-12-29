class BasicObject
end
class Object < BasicObject
end
X2 = 3
module R
  def self.r = X2
end
class Foo
end
t = R.r
u = Foo::X2
v = ::X2
