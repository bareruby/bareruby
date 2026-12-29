class BasicObject
end
class Object < BasicObject
end
class E
  def self.r = @@u
end
class J
  @@j = 1
  class K
    def self.k = @@j
  end
end
@@t = 1
u = E.r
k = J::K.k
t = @@t
