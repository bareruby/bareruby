c = true
begin
  1
rescue
  if c
    a = 1
  else
    a = 2
  end
  a
  unless c
    b = 1
  else
    b = 2
  end
  b
  case
  when c then d = 1
  else d = 2
  end
  d
  while c
    if c
      g = 1
    else
      break
    end
    g
  end
  if c
    f = 1
  else
    retry
  end
  f
  begin
    1
  ensure
    h = 1
  end
  h
  if c
    q = 1
  else
    Primitive.raise_exception
  end
  q
end
