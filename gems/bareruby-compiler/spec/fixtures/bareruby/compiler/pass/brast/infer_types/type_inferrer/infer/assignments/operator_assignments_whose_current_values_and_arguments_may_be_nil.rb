class Integer
  def +(o) = o
  Primitive.native_def :-, function: :sub, returns: Int, parameters: { other: Int }
  def x = 1
  def x=(v)
    v
  end
end
t = true
a = (t ? 1 : nil)
c = 1
c -= a
a.x += 1
r = (a += 1)
