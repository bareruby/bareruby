class BasicObject
end
class Object < BasicObject
end
class Range
  def tag = @tag ? 1 : 2
  def store(v)
    @tag = v
  end
end
a = (1..2).tag
