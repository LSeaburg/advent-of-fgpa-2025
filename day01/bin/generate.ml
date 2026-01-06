open! Core
open! Hardcaml
open! Day01

let generate_day_01_rtl () =
  Core_unix.mkdir_p "build";
  let module C = Circuit.With_interface (Day01.Uart_io.I) (Day01.Uart_io.O) in
  let scope = Scope.create ~auto_label_hierarchical_ports:true ~flatten_design:true () in
  let circuit = C.create_exn ~name:"day01" (Day01.Uart_io.hierarchical scope) in
  let rtl_circuits =
    Rtl.create ~database:(Scope.circuit_database scope) Verilog [ circuit ]
  in
  let rtl = Rtl.full_hierarchy rtl_circuits |> Rope.to_string in
  Out_channel.write_all "build/day01.v" ~data:rtl
;;

let day_01_rtl_command =
  Command.basic
    ~summary:"Generate day01 top-level RTL (UART-facing)."
    [%map_open.Command
      let () = return () in
      fun () -> generate_day_01_rtl ()]
;;

let () =
  Command_unix.run
    (Command.group ~summary:"" [ "day01", day_01_rtl_command ])
;;
