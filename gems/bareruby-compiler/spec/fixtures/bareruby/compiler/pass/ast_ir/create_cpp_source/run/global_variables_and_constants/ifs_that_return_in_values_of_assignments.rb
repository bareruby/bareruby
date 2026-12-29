class BasicObject
end
class Object < BasicObject
end
def set(c)
  $level = c ? (return 3) : 4
  5
end
class Memo
  def self.take(a, b) = b
  def self.get(c) = (@@value ||= c ? (return 6) : 7)
  def self.put(c, n)
    take(n, @@value = c ? (return 8) : 9)
  end
end
d = Memo.get(true)
e = Memo.get(false)
class Child < Memo
  @@value = 1
  def self.fill(c, n)
    take(n, @@value &&= c ? (return 2) : 3)
  end
end
a = set(true)
b = set(false)
f = Memo.put(false, 1)
g = Child.fill(false, 1)
