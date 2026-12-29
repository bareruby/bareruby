class BasicObject
end
class Object < BasicObject
end

module M
end
class A < Object
  include M
  extend M
  C
end
