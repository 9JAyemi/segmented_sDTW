`ifndef CONSTANTS
  `define CONSTANTS
  `include "constants.vh"
`endif

// ---------------------------------------------------------------------------
// Boundary Buffer: stores one DP "boundary state" per segment
// ---------------------------------------------------------------------------
module boundary_buffer #(
    parameter DATA_WIDTH = `DATA_OUT_WIDTH + 1,   // width of loop_score_o
    parameter ADDR_WIDTH = `SEG_ADDR_WIDTH
)(
    input  wire                      clk,

    // write port (end of segment)
    input  wire                      wr_en,
    input  wire [ADDR_WIDTH-1:0]     wr_addr,
    input  wire signed [DATA_WIDTH-1:0] wr_data,

    // read port (start of next segment)
    input  wire                      rd_en,
    input  wire [ADDR_WIDTH-1:0]     rd_addr,
    output reg  signed [DATA_WIDTH-1:0] rd_data
);

    localparam DEPTH = (1 << ADDR_WIDTH);

    reg signed [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    always @(posedge clk) begin
        if (wr_en) begin
            mem[wr_addr] <= wr_data;
        end
        if (rd_en) begin
            rd_data <= mem[rd_addr];
        end
    end

endmodule
