class BasicObject
end
class Object < BasicObject
end
class Integer
  def bar = 1
  def m(a = bar) = a
end
r = 5.m
