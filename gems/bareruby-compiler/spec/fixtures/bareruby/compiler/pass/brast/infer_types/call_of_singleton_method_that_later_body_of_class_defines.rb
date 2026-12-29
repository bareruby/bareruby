class BasicObject
end
class Object < BasicObject
end

class A
  tag
end
class ::A
  def self.tag = 1
end
