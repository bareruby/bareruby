class BasicObject
end
class Object < BasicObject
end
def pass(n) = n
def config = Config
module Config
end
LIMIT = nil
LIMIT ||= 4
RATE = 2
RATE &&= 3
FLAG = false
a = (FLAG &&= true)
b = pass(EXTRA ||= 5)
c = (LIMIT &&= 6)
config::DEPTH ||= 7
Config ||= config
class Counter
  @@total ||= 1
  def self.memo = @@memo ||= 8
end
class Child < Counter
  LIMIT ||= 9
  @@total ||= 10
  d = (@@total &&= 11)
end
e = Counter.memo
