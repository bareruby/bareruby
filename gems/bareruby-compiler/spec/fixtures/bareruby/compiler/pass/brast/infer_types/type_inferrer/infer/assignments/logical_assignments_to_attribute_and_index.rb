class Integer
  def x = nil
  def x=(v)
    v
  end
  def [](i) = i
  def []=(i, v)
    v
  end
end
2.x ||= 2.5
2[1] &&= 3.5
