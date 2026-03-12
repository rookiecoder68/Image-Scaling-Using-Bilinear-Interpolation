`timescale 1ns / 1ps

module top #(
    parameter H_IN  = 480,
    parameter W_IN  = 640,
    parameter H_OUT = 1080,
    parameter W_OUT = 1920,
    parameter NO_OF_CHANNELS = 3
)(
    input  clk,
    input  reset,
    output reg done
);

reg [7:0] input_image[0:(H_IN * W_IN * NO_OF_CHANNELS - 1)];
reg [7:0] output_image[0:(H_OUT * W_OUT * NO_OF_CHANNELS - 1)];

reg write_done;

initial begin
    done = 0;
    write_done = 0;
    $readmemh("input.hex", input_image);
end

    localparam [31:0] SCALE_X_NUM = (W_IN - 1) << 8;  // Numerator (in 8.8 fixed point)
    localparam [31:0] SCALE_X_DEN = (W_OUT - 1);      // Denominator
    localparam [31:0] SCALE_Y_NUM = (H_IN - 1) << 8;  // Numerator (in 8.8 fixed point)
    localparam [31:0] SCALE_Y_DEN = (H_OUT - 1);      // Denominator


    localparam S_IDLE       = 4'd0;
    localparam S_CALC_MAP   = 4'd1; 
    localparam S_FETCH      = 4'd2; 
    localparam S_CALC_TOP   = 4'd3; 
    localparam S_CALC_BOT   = 4'd4; 
    localparam S_CALC_VERT  = 4'd5; 
    localparam S_WRITE      = 4'd6; 
    localparam S_NEXT_CHAN  = 4'd7; 
    localparam S_NEXT_PIXEL = 4'd8; 
    localparam S_DONE       = 4'd9;

    reg [3:0] state;

    // Counters
    reg [15:0] out_x;
    reg [15:0] out_y;
    reg [1:0]  ch_idx; 

    // Coordinate Mapping (Fixed Point)
    reg [31:0] map_x, map_y;
    reg [7:0] weight_a, weight_b;
    
    // Extracted Integer Coordinates & Weights
    wire [23:0] x0 = map_x[31:8];
    wire [23:0] y0 = map_y[31:8];
    
    // Boundary condition
    wire [23:0] x1 = (x0 + 1 >= W_IN) ? (W_IN - 1) : (x0 + 1);
    wire [23:0] y1 = (y0 + 1 >= H_IN) ? (H_IN - 1) : (y0 + 1);

    // Neighbor Buffers
    reg [7:0] p00, p10, p01, p11;

    // Intermediate Results
    reg [7:0] res_top, res_bot;
    reg [7:0] final_result;  
    
    reg [7:0] alu_base, alu_neighbor, alu_weight;
    
    // Step A: Difference
    wire signed [9:0] diff;
    assign diff = $signed({1'b0, alu_neighbor}) - $signed({1'b0, alu_base});

    // Step B: Multiply (Uses DSP)
    wire signed [18:0] prod;
    assign prod = diff * $signed({1'b0, alu_weight});

    // Step C: Scale & Add
    wire [7:0] alu_result;
    assign alu_result = alu_base + prod[15:8];

    // ALU Mux Control
    always @(*) begin
        alu_base = 0; alu_neighbor = 0; alu_weight = 0;
        case(state)
            S_CALC_TOP:  begin alu_base = p00; alu_neighbor = p10; alu_weight = weight_a; end
            S_CALC_BOT:  begin alu_base = p01; alu_neighbor = p11; alu_weight = weight_a; end
            S_CALC_VERT: begin alu_base = res_top; alu_neighbor = res_bot; alu_weight = weight_b; end
        endcase
    end

    always @(posedge clk) begin
        if (reset) begin
            state <= S_IDLE;
            out_x <= 0;
            out_y <= 0;
            ch_idx <= 0;
            done <= 0;
        end else begin
            case(state)
                S_IDLE: begin
                    done <= 0;
                    state <= S_CALC_MAP;
                end

                S_CALC_MAP: begin
                    // map = (out_coord * num) / den
                    // Keep result in fixed-point 8.8 format
                    map_x <= (out_x * SCALE_X_NUM) / SCALE_X_DEN;
                    map_y <= (out_y * SCALE_Y_NUM) / SCALE_Y_DEN;
                    ch_idx <= 0; 
                    state <= S_FETCH;
                end

                S_FETCH: begin
                    // Now map_x and map_y are updated, extract weights
                    weight_a <= map_x[7:0];
                    weight_b <= map_y[7:0];
                    // Linear Index = ((y * Width + x) * NumChannels) + Channel
                    p00 <= input_image[((y0 * W_IN + x0) * NO_OF_CHANNELS) + ch_idx];
                    p10 <= input_image[((y0 * W_IN + x1) * NO_OF_CHANNELS) + ch_idx];
                    p01 <= input_image[((y1 * W_IN + x0) * NO_OF_CHANNELS) + ch_idx];
                    p11 <= input_image[((y1 * W_IN + x1) * NO_OF_CHANNELS) + ch_idx];
                    state <= S_CALC_TOP;
                end

                // Compute
                S_CALC_TOP: begin
                    res_top <= alu_result;
                    state <= S_CALC_BOT;
                end

                S_CALC_BOT: begin
                    res_bot <= alu_result;
                    state <= S_CALC_VERT;
                end

                S_CALC_VERT: begin
                    final_result <= alu_result;
                    state <= S_WRITE;
                end

                // Output
                S_WRITE: begin
                    output_image[((out_y * W_OUT + out_x) * NO_OF_CHANNELS) + ch_idx] <= final_result;
                    state <= S_NEXT_CHAN;
                end

                // 5. Loops
                S_NEXT_CHAN: begin
                    if (ch_idx < NO_OF_CHANNELS - 1) begin
                        ch_idx <= ch_idx + 1;
                        state <= S_FETCH; 
                    end else begin
                        state <= S_NEXT_PIXEL;
                    end
                end

                S_NEXT_PIXEL: begin
                    if (out_x < W_OUT - 1) begin
                        out_x <= out_x + 1;
                        state <= S_CALC_MAP;
                    end else begin
                        out_x <= 0;
                        if (out_y < H_OUT - 1) begin
                            out_y <= out_y + 1;
                            state <= S_CALC_MAP;
                        end else begin
                            state <= S_DONE;
                        end
                    end
                end

                S_DONE: begin
                    done <= 1;
                end
            endcase
        end
    end

// Write to file
always @(posedge clk) begin
    if (done && !write_done) begin
        write_done <= 1;
        $writememh("output.hex", output_image);
    end
end

endmodule