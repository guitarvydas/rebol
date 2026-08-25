x: 10
print x

square: func [x] [x * x]
print square 5

digits: charset "0123456789"
parse "416-555-1234" [3 digits "-" 3 digits]
