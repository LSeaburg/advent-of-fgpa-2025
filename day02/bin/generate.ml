open! Core
open! Hardcaml
open! Day02

let generate_day_02_rtl () =
  Core_unix.mkdir_p "build";
  let module C = Circuit.With_interface (Day02.Uart_io.I) (Day02.Uart_io.O) in
  let scope = Scope.create ~auto_label_hierarchical_ports:true ~flatten_design:true () in
  let circuit = C.create_exn ~name:"day02" (Day02.Uart_io.hierarchical scope) in
  let rtl_circuits =
    Rtl.create ~database:(Scope.circuit_database scope) Verilog [ circuit ]
  in
  let rtl = Rtl.full_hierarchy rtl_circuits |> Rope.to_string in
  Out_channel.write_all "build/day02.v" ~data:rtl
;;

let day_02_rtl_command =
  Command.basic
    ~summary:"Generate day02 top-level RTL (UART-facing)."
    [%map_open.Command
      let () = return () in
      fun () -> generate_day_02_rtl ()]
;;

let () =
  Command_unix.run
    (Command.group ~summary:"" [ "day02", day_02_rtl_command ])
;;
