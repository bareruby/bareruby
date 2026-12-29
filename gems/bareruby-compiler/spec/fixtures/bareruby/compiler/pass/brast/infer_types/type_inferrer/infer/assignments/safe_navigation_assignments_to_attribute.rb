class Integer
  def x = 1
  def x=(v)
    v
  end
  def +(o) = o
end
t = true
a = (t ? 1 : nil)
r = (a&.x = 2)
w = (a&.x += 1)
s = (a&.x ||= 3)
u = (nil&.x = (y = 4))
z = y
