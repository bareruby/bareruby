class BasicObject
end
class Object < BasicObject
end
module M
  class Q
    def self.w = 2
  end
end
module N
  include M
  def self.n = Q.w
end
s = N.n
