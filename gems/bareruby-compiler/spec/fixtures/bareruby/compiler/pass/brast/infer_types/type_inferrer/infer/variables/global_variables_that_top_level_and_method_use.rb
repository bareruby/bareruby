class BasicObject
end
class Object < BasicObject
end
class Integer
  def +(o) = o
end
def read_g = $g
$g = 1
w = read_g
$h = 2
$h += 1
$k ||= 1.5
