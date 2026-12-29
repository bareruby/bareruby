class NilClass
  def x=(v)
    v
  end
end
class Integer
  def x=(v)
    v
  end
  def []=(i, v)
    v
  end
end
t = true
a = (t ? 1 : nil)
a.x = 2
a[0] = 3
