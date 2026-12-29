class BasicObject
end
class Object < BasicObject
end
class F
  @@x ||= 1
  def self.inc = (@@x &&= 2)
  def self.y = (@@y &&= 3)
end
class G < F
  @@x ||= 4
  @@g ||= 5
  def self.fill = (@@x ||= 6)
end
F.inc
F.y
G.fill
