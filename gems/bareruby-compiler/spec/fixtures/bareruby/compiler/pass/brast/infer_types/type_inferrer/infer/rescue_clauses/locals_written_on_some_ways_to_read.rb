c = true
begin
  1
rescue
  if c
    a = 1
  end
  a
  c && b = true
  b
  c || d = true
  d
  while c
    g = 1
  end
  g
  begin
    f = 1
  rescue
  end
  f
  x ||= 1
  c&.foo(m = 1)
  m
  begin
    k = 1
  end while c
  k
end
