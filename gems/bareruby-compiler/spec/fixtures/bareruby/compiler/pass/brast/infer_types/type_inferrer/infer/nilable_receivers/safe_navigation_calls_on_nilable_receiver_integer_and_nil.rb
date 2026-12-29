class Integer
  def m(v) = v
end
t = true
a = (t ? 1 : nil)
r = a&.m(x = 2.5)
y = x
s = 1&.m(1.5)
u = nil&.m(1)
