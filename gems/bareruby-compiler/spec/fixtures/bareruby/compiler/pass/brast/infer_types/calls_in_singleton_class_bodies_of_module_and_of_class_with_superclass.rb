class BasicObject
end
class Object < BasicObject
end

class Module < Object
end
class Class < Module
end
class Module
  def self.tag = 1
end
class Class
  def self.tag = 1.5
end
module M
end
class Parent
end
class Child < Parent
end
class << M
  tag
end
class << Child
  tag
end
