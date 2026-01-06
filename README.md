# Advent of FGPA 2025

My attempt at [Advent of FPGA](https://blog.janestreet.com/advent-of-fpga-challenge-2025/).

I have implemented Day 1 in Verilog (core circuit only) and Hardcaml with UART I/O.
I have implemented Day 2 in Hardcaml with UART I/O.

Detailed READMEs for each day are within their respective directories.

I ran synthesis and timing, but did not run either of these designs on real hardware.

## Background

In school one of my favorite projects was doing the design, synthesis, and place-and-route for a k-Nearest Neighbors module.  A coworker of mine had been talking about working with FPGAs, and when I saw the Advent of FPGA challenge I thought it would be a good reason to try and revisit it.

In addition to being rusty in hardware design, being new to Ocaml was another huge learning curve during this challenge.  While I had written Python solutions for all of the days I was only able to convert these first 2 to Hardcaml.  It has been several years since writing Verilog, and while I still remembered some things, trying to re-learn all of that, in addition to trying to implement those concepts in Ocaml/Hardcaml, proved a far too ambitious task for me to do much more than what is here.

I don't think I was the target demographic for this challenge, but I did learn a lot doing it.

## Disclaimer

Both designs use a helper module, print_decimal_outputs, from the challenge orgainizer, asinghani's, public repository.  Additionally, I utilized AI tools to help me learn/write Ocaml and Hardcaml, largely during the implementation of day 2.  

However, once I had a working day 2 solution, I adapted it to write the solution for day 1 with minimal help from AI tooling.  The day 1 solution does still of course use print_decimal_outputs from asinghani's repo.
