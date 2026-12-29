class Integer
  def x = nil
  def x=(v)
    v
  end
  def [](i) = 1
  def []=(i, v)
    v
  end
end
r = (2.x ||= 1.5)
s = (2.x &&= 1.5)
t = (2[0] ||= 2_147_483_648)
