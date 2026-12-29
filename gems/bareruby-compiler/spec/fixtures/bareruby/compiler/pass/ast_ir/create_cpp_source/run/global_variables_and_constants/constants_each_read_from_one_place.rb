class BasicObject
end
class Object < BasicObject
end
LIMIT = 10
module Config
  RATE = 2.5
  def self.rate = RATE
  class << self
    SIZE = 3
    def size = SIZE
  end
end
def config = Config
def add(a, b) = b
Config::DEPTH = 4
::TOP = 5
config::WIDTH = 6
NONE = nil
K = Config
a = Config.rate
b = Config.size
c = K::DEPTH
d = ::TOP
e = config::WIDTH
f = (LAST = 7)
g = K.rate
h = add(LIMIT, (K2 = Config).size)
i = NONE ? 1 : 2
