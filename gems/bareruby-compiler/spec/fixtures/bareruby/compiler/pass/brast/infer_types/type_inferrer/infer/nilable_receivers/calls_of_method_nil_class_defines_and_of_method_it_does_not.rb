class NilClass
  def m = nil
end
class Integer
  def m = 1
  def n = 2.5
end
t = true
a = (t ? 1 : nil)
r = a.m
s = a.n
