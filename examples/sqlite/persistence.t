Separate runs use the same database file. Quotes in keys and values are stored as text.

  $ ./main.exe 'demo file.db' set "O'Brien" "It's SQLite"
  $ ./main.exe 'demo file.db' get "O'Brien"
  It's SQLite
  $ ./main.exe 'demo file.db' set "O'Brien" 'updated'
  $ ./main.exe 'demo file.db' get "O'Brien"
  updated
  $ ./main.exe 'demo file.db' get missing
  Key not found: missing
  [1]
