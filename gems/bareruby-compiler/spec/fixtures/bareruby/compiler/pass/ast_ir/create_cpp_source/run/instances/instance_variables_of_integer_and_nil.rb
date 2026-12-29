class BasicObject
end
class Object < BasicObject
end
class Integer
  def tag = @tag
  def store(v)
    @tag = v
  end
end
class NilClass
  def note = @note ? 1 : 2
end
a = 5.tag
b = nil.note
