class BasicObject
end
class Object < BasicObject
end
LIMIT = 10
RATE = nil
class Engine
end
class Base
  LIMIT = 20
end
class Outer < Base
  def self.limit = LIMIT
  def self.rate = RATE
  def self.engine = Engine
  a = limit
  LIMIT = 30
  RATE = 2.5
  Engine = nil
end
b = Outer.limit
c = Outer.rate
d = Outer.engine
e = Outer::LIMIT
f = Outer.rate ? 1 : 2
