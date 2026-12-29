class BasicObject
end
class Object < BasicObject
end
class P
  class K
    def self.v = 1
  end
end
class Foo < P
  def self.m = K.v
end
r = Foo.m
