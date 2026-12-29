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
class Array
  def [](index) = Primitive.array_element(index)
  def []=(index, value)
    Primitive.array_store(index, value)
  end
end
class Item
  attr_reader :number
  def initialize(number)
    @number = number
  end
end
class Box
  attr_accessor :item
end
class Shelf
  attr_accessor :box
end
class Counter
  @best = nil
  def self.best = @best
  def self.best=(item)
    @best = item
  end
end
shelf = Shelf.new
items = [nil, Item.new(9)]
i = 0
while i < 6
  item = Item.new(i)
  shelf.box = Box.new if i == 1
  box = shelf.box
  box.item = item if box && i < 3
  items[0] = item if i == 3
  Counter.best = item if i == 4
  i += 1
end
box = shelf.box
kept = box.item if box
show(kept.number) if kept
first = items[0]
show(first.number) if first
best = Counter.best
show(best.number) if best
