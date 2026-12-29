class BasicObject
end
class Object < BasicObject
end

class Module < Object
end
class Class < Module
end
class Class
  def mark(x) = x
end
class A
  class << self
    def mark(x) = false
    result = mark(7)
  end
end
