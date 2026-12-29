class BasicObject
  def initialize = nil
end
module Kernel
  Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
  Primitive.native_def :show, function: :show, returns: nil, parameters: { value: Int }
end
class Object < BasicObject
  include Kernel
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Integer
  Primitive.native_def :+, function: :plus, returns: Int, parameters: { self: Int, other: Int }
  Primitive.native_def :<, function: :less, returns: Bool, parameters: { self: Int, other: Int }
end
class Flag
  def initialize
    @value = true
  end
  def once = yield(5)
end
class Counter
  def initialize
    @value = 7
  end
  def again(n, &block)
    yield n
    again(n + -1, &block) if 1 < n
    nil
  end
  def count(n)
    again(n) do |v|
      Flag.new.once { |w| show(w + v) }
      @value = @value + 1
      show(@value)
      nil
    end
  end
end
Counter.new.count(2)
