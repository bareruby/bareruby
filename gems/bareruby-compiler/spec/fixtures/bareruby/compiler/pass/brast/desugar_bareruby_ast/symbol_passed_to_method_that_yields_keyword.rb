class Integer
  def add(by: 1) = by
end
def give
  yield 3
  yield 3, by: 4
end
give(&:add)
