
`timescale 1ns / 1ps

module tb_cordic;

    localparam DATA_WIDTH = 16;
    localparam ITERATIONS = 12;
    localparam CLK_PERIOD = 10;

    reg clk;
    reg rst_n;
    reg start;

    reg signed [DATA_WIDTH-1:0] angle_in;

    wire signed [DATA_WIDTH-1:0] x_out;
    wire signed [DATA_WIDTH-1:0] y_out;

    wire busy;
    wire done;

    integer angle;
    integer cycles;
    integer total_tests;
    integer failed_tests;

    integer worst_cos_angle;
    integer worst_sin_angle;

    integer min_cycles;
    integer max_cycles;
    integer total_cycles;

    real pi;
    real radians;

    real actual_cos;
    real actual_sin;

    real expected_cos;
    real expected_sin;

    real error_cos;
    real error_sin;

    real max_cos_error;
    real max_sin_error;

    // DUT instantiation
    cordic #(
        .DATA_WIDTH(DATA_WIDTH),
        .ITERATIONS(ITERATIONS)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .angle_in(angle_in),
        .x_out(x_out),
        .y_out(y_out),
        .busy(busy),
        .done(done)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // Test one angle
    task test_angle;
        input integer angle_deg;

        begin

            // Encode angle: 256 units per degree
            @(negedge clk);

            angle_in = angle_deg * 256;
            start = 1;

            // Start calculation
            @(negedge clk);
            start = 0;

            // Count computation clock cycles
            cycles = 0;

            while (done !== 1'b1) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end

            // Convert Q2.14 output into real values
            actual_cos = $itor(x_out) / 16384.0;
            actual_sin = $itor(y_out) / 16384.0;

            // Software reference
            radians = angle_deg * pi / 180.0;

            expected_cos = $cos(radians);
            expected_sin = $sin(radians);

            // Absolute errors
            if (actual_cos >= expected_cos)
                error_cos = actual_cos - expected_cos;
            else
                error_cos = expected_cos - actual_cos;

            if (actual_sin >= expected_sin)
                error_sin = actual_sin - expected_sin;
            else
                error_sin = expected_sin - actual_sin;

            // Track maximum cosine error
            if (error_cos > max_cos_error) begin
                max_cos_error = error_cos;
                worst_cos_angle = angle_deg;
            end

            // Track maximum sine error
            if (error_sin > max_sin_error) begin
                max_sin_error = error_sin;
                worst_sin_angle = angle_deg;
            end

            // Track clock cycles
            total_cycles = total_cycles + cycles;

            if (cycles < min_cycles)
                min_cycles = cycles;

            if (cycles > max_cycles)
                max_cycles = cycles;

            total_tests = total_tests + 1;

            // Check acceptance criterion
            if ((error_cos > 0.002) ||
                (error_sin > 0.002)) begin

                failed_tests = failed_tests + 1;

                $display("FAIL: Angle=%0d, Cos Error=%f, Sin Error=%f",
                         angle_deg, error_cos, error_sin);

            end

        end
    endtask

    // Main test sequence
    initial begin

        // Initialize
        pi = 3.141592653589793;

        rst_n = 0;
        start = 0;
        angle_in = 0;

        total_tests = 0;
        failed_tests = 0;

        max_cos_error = 0.0;
        max_sin_error = 0.0;

        worst_cos_angle = 0;
        worst_sin_angle = 0;

        min_cycles = 100000;
        max_cycles = 0;
        total_cycles = 0;

        // Reset
        #(CLK_PERIOD * 2);
        rst_n = 1;

        $display("\n");
        $display("==============================================");
        $display(" CORDIC EXHAUSTIVE TEST - 12 ITERATIONS");
        $display("==============================================");

        // Test all integer angles from -90 to +90
        for (angle = -90; angle <= 90; angle = angle + 1) begin
            test_angle(angle);
        end

        // Final report
        $display("\n");
        $display("==============================================");
        $display("          FINAL CORDIC TEST REPORT");
        $display("==============================================");

        $display("Total angles tested       : %0d", total_tests);
        $display("Failed tests              : %0d", failed_tests);

        $display("----------------------------------------------");

        $display("Maximum cosine error     : %f", max_cos_error);
        $display("Worst cosine error angle : %0d degrees",
                 worst_cos_angle);

        $display("Maximum sine error       : %f", max_sin_error);
        $display("Worst sine error angle   : %0d degrees",
                 worst_sin_angle);

        $display("----------------------------------------------");

        $display("Minimum clock cycles     : %0d", min_cycles);
        $display("Maximum clock cycles     : %0d", max_cycles);

        $display("Average clock cycles     : %f",
                 $itor(total_cycles) / total_tests);

        $display("----------------------------------------------");

        if ((failed_tests == 0) &&
            (max_cos_error <= 0.002) &&
            (max_sin_error <= 0.002)) begin

            $display("RESULT: PASS");
            $display("All acceptance tests satisfied.");

        end
        else begin

            $display("RESULT: FAIL");
            $display("Accuracy requirement not satisfied.");

        end

        $display("==============================================");

        $finish;

    end

    // Timeout protection
    initial begin
        #100000;
        $display("ERROR: SIMULATION TIMEOUT");
        $finish;
    end

endmodule
