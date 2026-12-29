class BasicObject
end
class Object < BasicObject
end

class Module < Object
end
class Class < Module
end
def me = self
me
class A
  me
end
