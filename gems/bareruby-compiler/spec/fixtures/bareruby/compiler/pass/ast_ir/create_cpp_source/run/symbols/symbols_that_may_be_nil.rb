class BasicObject
end
class Object < BasicObject
  Primitive.native_def :show, function: :show, returns: nil, parameters: { symbol: Symbol }
end
class Class
  def new(...) = Primitive.new_instance(...)
end
class Array
  def [](index) = Primitive.array_element(index)
end
class Memo
  def initialize(mode)
    @mode = mode if mode
  end
  def mode = @mode
end
def low(wanted) = (:low if wanted)
def mode_of(symbol) = Memo.new(symbol).mode || :none
show(low(true) || :high)
show(low(false) || :high)
show(mode_of(:on))
show(mode_of(nil))
list = [:first, nil]
show(list[0] || :none)
show(list[1] || :none)
last = nil
last ||= :last
show(last)
last = nil
last ||= low(true)
show(last) if last
