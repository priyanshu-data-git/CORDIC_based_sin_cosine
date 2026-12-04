
`timescale 1ns / 1ps

module tb_complete_cordic;

    // Parameters
    localparam DATA_WIDTH = 16;
    localparam ITERATIONS = 12;
    localparam ERROR_LIMIT = 0.002;

    // DUT inputs
    reg clk;
    reg rst_n;
    reg start;
    reg [16:0] angle_in;

    // DUT outputs
    wire signed [DATA_WIDTH-1:0] x_out;
    wire signed [DATA_WIDTH-1:0] y_out;
    wire busy;
    wire done;

    // DUT instantiation
    complete_cordic #(
        .DATA_WIDTH(DATA_WIDTH),
        .ITERATIONS(ITERATIONS)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .angle_in(angle_in),
        .x_out(x_out),
        .y_out(y_out),
        .busy(busy),
        .done(done)
    );

    // Clock generation: 10 ns period
    always #5 clk = ~clk;

    // Test variables
    integer angle_deg;
    integer total_tests;
    integer failed_tests;
    integer cycle_count;

    integer min_cycles;
    integer max_cycles;

    real angle_rad;
    real expected_cos;
    real expected_sin;

    real actual_cos;
    real actual_sin;

    real cos_error;
    real sin_error;

    real max_cos_error;
    real max_sin_error;

    integer worst_cos_angle;
    integer worst_sin_angle;

    initial begin

        // Initialize signals
        clk = 0;
        rst_n = 0;
        start = 0;
        angle_in = 0;

        total_tests = 0;
        failed_tests = 0;

        min_cycles = 999999;
        max_cycles = 0;

        max_cos_error = 0.0;
        max_sin_error = 0.0;

        worst_cos_angle = 0;
        worst_sin_angle = 0;

        // Reset
        #20;
        rst_n = 1;
        #10;

        $display("==============================================");
        $display(" FULL-CIRCLE CORDIC TEST - 12 ITERATIONS");
        $display("==============================================");

        // Named block for timeout handling
        begin : test_loop

            // Test all angles from 0 to 360 degrees
            for (angle_deg = 0; angle_deg <= 360;
                 angle_deg = angle_deg + 1) begin

                total_tests = total_tests + 1;

                // Convert degrees into input format
                // Input = degrees * 256
                angle_in = angle_deg * 256;

                // Calculate expected values
                angle_rad = angle_deg * 3.141592653589793 / 180.0;

                expected_cos = $cos(angle_rad);
                expected_sin = $sin(angle_rad);

                // Start calculation
                @(negedge clk);
                start = 1;

                @(negedge clk);
                start = 0;

                // Wait for completion
                cycle_count = 0;

                while ((done !== 1'b1) &&
                       (cycle_count < 100)) begin

                    @(negedge clk);
                    cycle_count = cycle_count + 1;

                end

                // Timeout check
                if (done !== 1'b1) begin

                    $display("TIMEOUT at angle %0d", angle_deg);

                    failed_tests = failed_tests + 1;

                    disable test_loop;

                end

                // Convert fixed-point outputs to real values
                actual_cos = $itor(x_out) / 16384.0;
                actual_sin = $itor(y_out) / 16384.0;

                // Calculate absolute errors
                cos_error = actual_cos - expected_cos;
                sin_error = actual_sin - expected_sin;

                if (cos_error < 0)
                    cos_error = -cos_error;

                if (sin_error < 0)
                    sin_error = -sin_error;

                // Track maximum cosine error
                if (cos_error > max_cos_error) begin

                    max_cos_error = cos_error;
                    worst_cos_angle = angle_deg;

                end

                // Track maximum sine error
                if (sin_error > max_sin_error) begin

                    max_sin_error = sin_error;
                    worst_sin_angle = angle_deg;

                end

                // Accuracy check
                if ((cos_error > ERROR_LIMIT) ||
                    (sin_error > ERROR_LIMIT)) begin

                    failed_tests = failed_tests + 1;

                    $display(
                        "FAIL | Angle=%0d | CosErr=%f | SinErr=%f",
                        angle_deg, cos_error, sin_error
                    );

                end

                // Track cycle statistics
                if (cycle_count < min_cycles)
                    min_cycles = cycle_count;

                if (cycle_count > max_cycles)
                    max_cycles = cycle_count;

            end

        end

        // Final report
        $display("");
        $display("==============================================");
        $display("          FINAL CORDIC TEST REPORT");
        $display("==============================================");

        $display("Total angles tested       : %0d", total_tests);
        $display("Failed tests              : %0d", failed_tests);

        $display("----------------------------------------------");

        $display("Maximum cosine error      : %f", max_cos_error);
        $display("Worst cosine error angle  : %0d degrees",
                 worst_cos_angle);

        $display("Maximum sine error        : %f", max_sin_error);
        $display("Worst sine error angle    : %0d degrees",
                 worst_sin_angle);

        $display("----------------------------------------------");

        $display("Minimum cycles            : %0d", min_cycles);
        $display("Maximum cycles            : %0d", max_cycles);

        if (failed_tests == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: SOME TESTS FAILED");

        $display("==============================================");

        $finish;

    end

endmodule
