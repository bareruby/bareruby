class BasicObject
end
class Object < BasicObject
end
class Integer
  def add(n) = n
end
class NilClass
  def add(n) = 0
end
def log = 1
def maybe(c) = c ? 1 : nil
def safe(c)
  maybe(c)&.add((nil || (return 2); 0))
  3
end
def both(c)
  maybe(c).add((nil || (return 4); 0))
  missing
end
def picked(c) = log.add(maybe(c)&.add((nil || (return 5); 0)) ? 1 : 2)
safe(true)
both(true)
picked(true)
