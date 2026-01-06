// C++ testbench for Verilator
#include <iostream>
#include <fstream>
#include <sstream>
#include <string>
#include <iomanip>
#include <cstdlib>
#include <bitset>
#include <vector>
#include <verilated.h>
#include "Vday01.h"

int main(int argc, char** argv) {
    // Initialize Verilator
    Verilated::commandArgs(argc, argv);
    
    // Create instance
    Vday01* top = new Vday01;
    
    // Open files
    std::ifstream input_file("day01.txt");
    if (!input_file.is_open()) {
        std::cerr << "Error: Could not open test file" << std::endl;
        return 1;
    }
    
    // Initialize clock and reset
    top->clk = 0;
    top->rst = 1;
    top->in_valid = 0;
    top->last = 0;
    top->sign = 0;
    top->bcd0 = 0;
    top->bcd1 = 0;
    top->bcd2 = 0;
    
    // Reset sequence
    for (int i = 0; i < 5; i++) {
        top->clk = !top->clk;
        top->eval();
    }
    top->rst = 0;
    
    std::string line;
    
    while ( std::getline(input_file, line)) {
        if (line.empty()) continue;
        
        int num = stoi(line.substr(1));

        // Parse values
        top->sign = (line[0] == 'L') ? 1 : 0;
        top->bcd0 = num % 10;
        top->bcd1 = num / 10 % 10;
        top->bcd2 = num / 100;
        
        // Apply in_valid for one cycle
        top->in_valid = 1;
        top->clk = !top->clk;
        top->eval();
        
        top->clk = !top->clk;
        top->eval();
        
        top->in_valid = 0;
        
        // Extra cycles before next input
        for (int i = 0; i < 4; i++) {
            top->clk = !top->clk;
            top->eval();
        }
    }

    // Set last
    top->last = 1;
    top->clk = !top->clk;
    top->eval();
    
    top->clk = !top->clk;
    top->eval();

    // Wait a few cycles to capture output
    bool output_captured = false;
    for (int i = 0; i < 5; i++) {
        top->clk = !top->clk;
        top->eval();
        
        // Check if output is valid
        if (top->out_valid) {
            output_captured = true;
            break;
        }
    }

    if (output_captured && top->out_valid) {
        // Write output as binary
        std::cout << "Part 1: " << top->part_one << "\n"
                  << "Part 2: " << top->part_two << std::endl;
    }
            
    input_file.close();
    
    top->final();
    delete top;
    return 0;
}
