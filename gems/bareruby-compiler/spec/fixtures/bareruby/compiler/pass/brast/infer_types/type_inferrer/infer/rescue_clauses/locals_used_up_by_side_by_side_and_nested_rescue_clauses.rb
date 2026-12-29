begin
  1
rescue A
  a = 1
  a
rescue B
  a = 2
  a
end
begin
  1
rescue
  b = 1
  begin
    2
  rescue
    d = 1
    d
    b = 2
  end
  b
end
