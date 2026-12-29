class BasicObject
end
class Object < BasicObject
end
class Range
  attr_reader :end
end
def second(first, second) = second.end
a = second(1..2, 3..4)
