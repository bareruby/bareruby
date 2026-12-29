class BasicObject
  def initialize = nil
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :==, function: :same, returns: Bool, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Node
  attr_reader :number, :following
  def initialize(number, following)
    @number = number
    @following = following
  end
end
def total(node)
  sum = 0
  while node
    sum = sum + sum + node.number
    node = node.following
  end
  sum
end
def skipped
  head = nil
  i = 0
  while i < 5
    head = Node.new(i, head)
    i += 1
    next if i == 2
    head = Node.new(1, head)
  end
  total(head)
end
def broken
  head = nil
  i = 0
  found = while i < 5
    head = Node.new(i, head)
    break Node.new(3, head) if i == 3
    i += 1
  end
  total(found) + total(head)
end
def returned(limit)
  head = nil
  i = 0
  while i < 5
    head = Node.new(i, head)
    return Node.new(4, head) if i == limit
    i += 1
  end
  head
end
def tested
  head = nil
  i = 0
  while total(head = Node.new(i, head)) < 40
    head = Node.new(1, head)
    i += 1
  end
  total(head)
end
def nested
  rows = nil
  i = 0
  while i < 3
    row = nil
    j = 0
    while j < 3
      row = Node.new(j, row)
      rows = Node.new(i, rows) if j == i
      j += 1
    end
    rows = Node.new(total(row), rows)
    i += 1
  end
  total(rows)
end
show(skipped)
show(broken)
show(total(returned(2)))
show(total(returned(7)))
show(tested)
show(nested)
