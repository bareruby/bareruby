t = true
x = 1
while t
  t && (x = nil; break)
  y = x
  t || (x = nil; break)
  z = x
end
