module Server = Cohttp_eio.Server

let read_port () =
  let port = ref 8080 in
  Arg.parse
    [
      ( "--port",
        Arg.Set_int port,
        "PORT Bind to this loopback port (default: 8080)" );
    ]
    (fun arg -> raise (Arg.Bad ("Unexpected argument: " ^ arg)))
    "Usage: main.exe [--port PORT]";
  if !port < 0 || !port > 65535 then (
    prerr_endline "Expected a port from 0 to 65535.";
    exit 2);
  !port

exception Response_sent

let http_server =
  Server.make
    ~callback:(fun _ request _body writer ->
      Quote_http.respond request writer;
      (* respond_string flushes before returning. End the HTTP keep-alive loop. *)
      raise Response_sent)
    ()

let handle_connection ~timeout flow peer =
  Eio.Time.Timeout.run_exn timeout @@ fun () ->
  Eio.Switch.run @@ fun sw ->
  let input = Eio.Buf_read.of_flow ~max_size:16_384 flow in
  Eio.Buf_write.with_flow flow @@ fun output ->
  try Server.callback http_server (sw, peer) input output
  with Response_sent -> ()

let on_error = function
  | Eio.Time.Timeout | Eio.Buf_read.Buffer_limit_exceeded -> ()
  | exn -> Eio.traceln "Connection failed: %s" (Printexc.to_string exn)

let serve ~net ~clock ~port =
  Eio.Switch.run @@ fun sw ->
  let addr = `Tcp (Eio.Net.Ipaddr.V4.loopback, port) in
  let listener = Eio.Net.listen net ~sw ~reuse_addr:true ~backlog:32 addr in
  let stop, stop_resolver = Eio.Promise.create () in
  let shutting_down = Atomic.make false in
  let signal_received = Eio.Condition.create () in
  let request_shutdown _ =
    Atomic.set shutting_down true;
    Eio.Condition.broadcast signal_received
  in
  Eio_unix.set_signal Sys.sigint (Sys.Signal_handle request_shutdown);
  Eio_unix.set_signal Sys.sigterm (Sys.Signal_handle request_shutdown);
  (match Eio.Net.listening_addr listener with
  | `Tcp (_, port) -> Printf.printf "Listening on http://127.0.0.1:%d\n%!" port
  | `Unix _ -> assert false);
  let timeout = Eio.Time.Timeout.seconds clock 5. in
  Eio.Fiber.first
    (fun () ->
      Eio.Net.run_server ~max_connections:64 ~stop ~on_error listener
        (handle_connection ~timeout))
    (fun () ->
      Eio.Condition.loop_no_mutex signal_received (fun () ->
          if Atomic.get shutting_down then Some () else None);
      Eio.Promise.resolve stop_resolver ();
      Eio.Time.Mono.sleep clock 1.)

let () =
  let port = read_port () in
  Eio_main.run @@ fun env ->
  serve ~net:(Eio.Stdenv.net env) ~clock:(Eio.Stdenv.mono_clock env) ~port
