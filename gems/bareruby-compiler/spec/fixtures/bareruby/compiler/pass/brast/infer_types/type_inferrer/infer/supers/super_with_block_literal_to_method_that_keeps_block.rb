class BasicObject
end
class Object < BasicObject
end
class P
  def self.k(&f) = f
end
class Q < P
  def self.k
    v = 1
    super { v }
    v = nil
  end
end
h = Q.k
