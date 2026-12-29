class BasicObject
end
class Object < BasicObject
end
class Range
  attr_reader :begin, :end
  def exclude_end? = @exclude_end
end
def first(range) = range.begin
a = 1..2.5
b = first(a)
c = a.end
d = (3...)
e = d.exclude_end?
f = (3..nil).begin
g = (..4).end
h = (i = 5; i)..6
j = h.end
k = d.end
