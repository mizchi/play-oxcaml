open Sqlite3

let with_statement db sql params run =
  let stmt = prepare db sql in
  Fun.protect
    ~finally:(fun () -> ignore (finalize stmt))
    (fun () ->
      Rc.check (bind_values stmt params);
      run stmt)

let set path key value =
  let& db = db_open path in
  Rc.check
    (exec db
       {|
       CREATE TABLE IF NOT EXISTS entries (
         key TEXT PRIMARY KEY NOT NULL,
         value TEXT NOT NULL
       )
       |});
  with_statement db
    {|
    INSERT INTO entries (key, value) VALUES (?1, ?2)
    ON CONFLICT(key) DO UPDATE SET value = excluded.value
    |}
    [ Data.TEXT key; Data.TEXT value ] (fun stmt -> Rc.check (step stmt))

let get path key =
  let& db = db_open ~mode:`READONLY path in
  with_statement db "SELECT value FROM entries WHERE key = ?1" [ Data.TEXT key ]
    (fun stmt ->
      match step stmt with
      | Rc.ROW -> Some (column_text stmt 0)
      | Rc.DONE -> None
      | _ -> raise (SqliteError (errmsg db)))

let () =
  try
    match Array.to_list Sys.argv with
    | [ _; path; "set"; key; value ] -> set path key value
    | [ _; path; "get"; key ] -> (
        match get path key with
        | Some value -> print_endline value
        | None ->
            Printf.eprintf "Key not found: %s\n" key;
            exit 1)
    | _ ->
        prerr_endline "Usage: main.exe DB (set KEY VALUE | get KEY)";
        exit 2
  with Error message | SqliteError message ->
    Printf.eprintf "SQLite: %s\n" message;
    exit 1
