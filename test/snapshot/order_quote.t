A quote shows each line subtotal followed by the order total.

  $ ../../bin/main.exe quote 2 125 3 200
  Line 1: 250 cents
  Line 2: 600 cents
  Total: 850 cents

The range includes the largest representable cent amount and zero-priced lines.

  $ ../../bin/main.exe quote 1 9223372036854775807 1 0
  Line 1: 9223372036854775807 cents
  Line 2: 0 cents
  Total: 9223372036854775807 cents

Invalid input, invalid orders, and overflowing prices report an error.

  $ ../../bin/main.exe quote 2
  Expected a unit price for each quantity.
  [2]
  $ ../../bin/main.exe quote 2 two
  Line 1: quantity and unit price must be integers.
  [2]
  $ ../../bin/main.exe quote
  An order must have at least one line.
  [2]
  $ ../../bin/main.exe quote 2 125 0 200
  Line 2: quantity must be positive.
  [2]
  $ ../../bin/main.exe quote 1 -1
  Line 1: unit price must be nonnegative.
  [2]
  $ ../../bin/main.exe quote 2 4611686018427387904
  Line 1: total exceeds the supported amount.
  [2]
  $ ../../bin/main.exe quote 1 9223372036854775807 1 1
  Line 2: total exceeds the supported amount.
  [2]
