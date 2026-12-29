class Integer
  def to_s = "i"
end
class NilClass
  def to_s = "n"
end
x = 1
s = "t"
y = (2 if x)
z = ("u" if x)
e = "#{x}#{s}#{y}#{z}#{}"
