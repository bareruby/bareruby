class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { text: String }
  Primitive.native_def :print, function: :print, returns: nil, parameters: { value: Int }
end
class String
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :-, function: :minus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
end
class Link
  attr_reader :value, :older
  def initialize(value, older)
    @value = value
    @older = older
  end
end
class Tag
  def initialize(count) = @count = count
  def add(count)
    return nil if count == 0
    $links = Link.new(count, $links)
    add(count - 1)
  end
  def to_s
    add(@count)
    "tag"
  end
end
$links = nil
show("#{Tag.new(3)} #{Tag.new(2)}")
link = $links
while link
  print(link.value)
  link = link.older
end
