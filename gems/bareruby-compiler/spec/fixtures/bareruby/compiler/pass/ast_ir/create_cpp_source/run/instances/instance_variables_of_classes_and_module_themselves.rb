class BasicObject
end
class Object < BasicObject
end
class Counter
  @count = 1
  @flag = true
  def self.count = @count
  def self.add(n)
    @count = n
  end
  def self.unset = @unset
end
class Child < Counter
  @count = 2.5
  def self.count = @count
end
module Config
  @kind = Counter
  def self.kind? = @kind ? true : false
end
a = Counter.count
b = Counter.add(4)
c = Child.count
d = Counter.unset
e = Config.kind?
f = Counter.count
