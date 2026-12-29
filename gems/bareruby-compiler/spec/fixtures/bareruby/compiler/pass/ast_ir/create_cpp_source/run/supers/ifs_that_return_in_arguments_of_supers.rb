class BasicObject
end
class Object < BasicObject
end
class Base
  def self.pick(a, b) = b
  def self.stop(n) = n
end
class Memo < Base
  def self.pick(a, b)
    super(a, if b then return 4 else 3 end)
    x = super(if a then return 5 else 6 end, b)
    x ? 1 : 2
  end
  def self.stop(n) = super((nil || (return n); 0))
end
y = Memo.pick(false, true)
z = Memo.stop(7)
