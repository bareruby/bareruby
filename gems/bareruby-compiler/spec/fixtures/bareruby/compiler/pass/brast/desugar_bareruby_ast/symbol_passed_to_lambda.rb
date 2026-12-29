class Proc
  def call(...) = Primitive.proc_call(...)
end
lambda(&:succ).call(3)
