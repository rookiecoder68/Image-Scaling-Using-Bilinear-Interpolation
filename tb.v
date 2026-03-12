`timescale 1ns / 1ps

module tb_top;

    // 1. Simulation Parameters
    // We use small resolutions for faster simulation, but you can change these 
    // to 640x480 -> 1920x1080 for full verification.
    parameter H_IN  = 480;
    parameter W_IN  = 640;
    parameter H_OUT = 1080;
    parameter W_OUT = 1920;
    parameter NO_OF_CHANNELS = 3; // 3 for RGB, 1 for Grayscale

    // 2. Signals
    reg clk;
    reg reset;
    wire done;

    // 3. Instantiate the Unit Under Test (UUT)
    top #(
        .H_IN(H_IN),
        .W_IN(W_IN),
        .H_OUT(H_OUT),
        .W_OUT(W_OUT),
        .NO_OF_CHANNELS(NO_OF_CHANNELS)
    ) uut (
        .clk(clk),
        .reset(reset),
        .done(done)
    );

    // 4. Clock Generation (100 MHz)
    always #5 clk = ~clk;

    // 5. Test Procedure
    initial begin
        // Initialize Inputs
        clk = 0;
        reset = 1;

        // Wait 100 ns for global reset to finish
        #100;
        reset = 0;
        
        $display("------------------------------------------------");
        $display("Simulation Started: %0dx%0d -> %0dx%0d (Channels: %0d)", 
                 W_IN, H_IN, W_OUT, H_OUT, NO_OF_CHANNELS);
        $display("------------------------------------------------");

        // Wait for the 'done' signal
        wait(done);
        
        // Add a small delay to ensure file writing is complete
        #100; 
        
        $display("------------------------------------------------");
        $display("Scaling Complete at time: %t", $time);
        $display("Output written to 'output.hex'");
        $display("------------------------------------------------");
        
        $finish;
    end

endmodule