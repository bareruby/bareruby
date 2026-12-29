class Integer
  def add(other = 1) = other
end
def give
  yield 3
  yield 3, 4
end
give(&:add)
