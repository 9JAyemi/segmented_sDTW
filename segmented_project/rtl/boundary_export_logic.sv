`ifndef CONSTANTS
  `define CONSTANTS
  `include "constants.vh"
`endif

// ---------------------------------------------------------------------------
// Boundary Export Logic
// - Captures the last-column PE value at the end of each segment and
//   writes it into the boundary buffer.
// ---------------------------------------------------------------------------
module boundary_export_logic #(
    parameter SCORE_WIDTH = `DATA_OUT_WIDTH + 1,
    parameter SEG_ADDR_W  = `SEG_ADDR_WIDTH
)(
    input  wire                       clk,
    input  wire                       rst_n,

    // From segmented controller / loader
    input  wire [SEG_ADDR_W-1:0]      seg_index,        // current segment ID
    input  wire                       seg_last_sample,  // 1 on last sample of segment

    // From PE_last_col_v2 / sDTW core
    input  wire                       loop_score_val,
    input  wire signed [SCORE_WIDTH-1:0] loop_score_o,

    // To boundary buffer
    output reg                        boundary_wr_en,
    output reg  [SEG_ADDR_W-1:0]      boundary_wr_addr,
    output reg  signed [SCORE_WIDTH-1:0] boundary_wr_data,

    // Optional visibility upstream
    output reg                        boundary_out_valid,
    output reg  signed [SCORE_WIDTH-1:0] boundary_out_value
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            boundary_wr_en     <= 1'b0;
            boundary_wr_addr   <= {SEG_ADDR_W{1'b0}};
            boundary_wr_data   <= {SCORE_WIDTH{1'b0}};
            boundary_out_valid <= 1'b0;
            boundary_out_value <= {SCORE_WIDTH{1'b0}};
        end else begin
            boundary_wr_en     <= 1'b0;
            boundary_out_valid <= 1'b0;

            // We only commit the boundary when:
            //   - last-col PE says the score is valid, AND
            //   - we are on the last sample of the segment
            if (loop_score_val && seg_last_sample) begin
                boundary_wr_en     <= 1'b1;
                boundary_wr_addr   <= seg_index;
                boundary_wr_data   <= loop_score_o;

                boundary_out_valid <= 1'b1;
                boundary_out_value <= loop_score_o;
            end
        end
    end

endmodule
