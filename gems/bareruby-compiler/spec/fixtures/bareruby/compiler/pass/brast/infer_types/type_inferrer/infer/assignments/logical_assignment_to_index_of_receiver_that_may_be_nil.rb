class Integer
  def [](i) = i
  def []=(i, v)
    v
  end
end
t = true
a = (t ? 1 : nil)
s = (a[0] ||= 4)
