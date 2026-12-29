class BasicObject
end
class Object < BasicObject
end
x = 1
class Outer
  a = 2
  module Inner
    a = 2.5
  end
  a = 3
  class << self
    b = true
  end
end
x = 4
class Outer
  a = 5
end
module Empty
end
