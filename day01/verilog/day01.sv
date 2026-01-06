module day01 (
    input logic       clk, rst,
    input logic       sign,
    input logic [3:0] bcd0,
    input logic [3:0] bcd1,
    input logic [3:0] bcd2,
    input logic       in_valid,
    input logic       last,
    output logic [15:0] part_one,
    output logic [15:0] part_two
    output logic        out_valid,
);

logic signed [11:0] position;     
logic        [15:0] part_one_acc;
logic        [15:0] part_two_acc;

// Combinational signals
logic signed [11:0] move;
logic signed [11:0] move_temp;
logic signed [11:0] position_new;
logic signed [11:0] temp_sum;
logic signed [11:0] temp_result;
logic               position_wraps;
logic               lands_on_zero;


always_comb begin
    // sign is 1 if number is negative, 0 if positive
    move_temp = signed'({8'd0, bcd1}) * 8'd10 + signed'({8'd0, bcd0});
    move = sign ? -move_temp : move_temp;
    
    temp_sum = position + move;
    position_wraps = (position != 12'd0) && ((temp_sum < 0) || (temp_sum > 100));
    
    // Since position is 0-99 and move is -99 to 99, temp_sum ranges from -99 to 198
    // So it only ever takes one addition/subtraction to mod it 100
    if (temp_sum < 0) begin
        temp_result = temp_sum + 12'd100;
    end else if (temp_sum > 99) begin
        temp_result = temp_sum - 12'd100;
    end else begin
        temp_result = temp_sum;
    end
    position_new = temp_result;
    
    lands_on_zero = (position_new == 12'd0) && (move != 12'd0);
end


always_ff @(posedge clk) begin
    if (rst) begin
        position <= 12'd50;
        part_one_acc <= 16'd0;
        part_two_acc <= 16'd0;
        out_valid <= 1'b0;
    end else begin

        if (in_valid) begin
            position <= position_new;
            
            part_one_acc <= part_one_acc + (lands_on_zero ? 16'd1 : 16'd0);
            part_two_acc <= part_two_acc + {12'd0, bcd2} + 
                           (position_wraps ? 16'd1 : 16'd0) +
                           (lands_on_zero ? 16'd1 : 16'd0);
        end
        
        out_valid <= last;
    end
end

assign part_one = part_one_acc;
assign part_two = part_two_acc;

endmodule
