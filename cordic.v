
module cordic #(
    parameter DATA_WIDTH = 16,
    parameter ITERATIONS = 12
)(
    input clk,
    input rst_n,
    input start,

    input signed [DATA_WIDTH-1:0] angle_in,

    output reg signed [DATA_WIDTH-1:0] x_out,
    output reg signed [DATA_WIDTH-1:0] y_out,

    output reg busy,
    output reg done
);

    // FSM states
    localparam IDLE    = 2'b00;
    localparam COMPUTE = 2'b01;

    reg [1:0] state;

    // Internal CORDIC registers
    reg signed [DATA_WIDTH-1:0] x_reg;
    reg signed [DATA_WIDTH-1:0] y_reg;
    reg signed [DATA_WIDTH-1:0] z_reg;

    // Iteration counter
    reg [3:0] iteration_count;

    // Next values from the single rotation unit
    reg signed [DATA_WIDTH-1:0] x_next;
    reg signed [DATA_WIDTH-1:0] y_next;
    reg signed [DATA_WIDTH-1:0] z_next;

    // Angle lookup table: units of 1/256 degree
    function [15:0] angle_lut;
        input [3:0] index;
        begin
            case (index)
                0:  angle_lut = 16'd11520;
                1:  angle_lut = 16'd6801;
                2:  angle_lut = 16'd3593;
                3:  angle_lut = 16'd1824;
                4:  angle_lut = 16'd916;
                5:  angle_lut = 16'd458;
                6:  angle_lut = 16'd229;
                7:  angle_lut = 16'd115;
                8:  angle_lut = 16'd57;
                9:  angle_lut = 16'd29;
                10: angle_lut = 16'd14;
                11: angle_lut = 16'd7;
                default: angle_lut = 16'd0;
            endcase
        end
    endfunction

    // Single reusable CORDIC rotation unit
    always @(*) begin

        if (z_reg >= 0) begin

            x_next = x_reg - (y_reg >>> iteration_count);
            y_next = y_reg + (x_reg >>> iteration_count);
            z_next = z_reg - angle_lut(iteration_count);

        end
        else begin

            x_next = x_reg + (y_reg >>> iteration_count);
            y_next = y_reg - (x_reg >>> iteration_count);
            z_next = z_reg + angle_lut(iteration_count);

        end

    end

    // FSM and sequential operation
    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            x_reg <= 0;
            y_reg <= 0;
            z_reg <= 0;

            x_out <= 0;
            y_out <= 0;

            iteration_count <= 0;

            busy <= 0;
            done <= 0;

        end

        else begin

            // DONE is a one-clock pulse
            done <= 0;

            case (state)

                // Wait for start
                IDLE: begin

                    busy <= 0;

                    if (start) begin

                        x_reg <= 16'sd9949;
                        y_reg <= 0;
                        z_reg <= angle_in;

                        iteration_count <= 0;

                        busy <= 1;
                        state <= COMPUTE;

                    end

                end

                // Perform one iteration per clock
                COMPUTE: begin

                    x_reg <= x_next;
                    y_reg <= y_next;
                    z_reg <= z_next;

                    if (iteration_count == ITERATIONS-1) begin

                        x_out <= x_next;
                        y_out <= y_next;

                        busy <= 0;
                        done <= 1;

                        state <= IDLE;

                    end

                    else begin

                        iteration_count <= iteration_count + 1'b1;

                    end

                end

                default: begin
                    state <= IDLE;
                    busy <= 0;
                end

            endcase

        end

    end

endmodule
