`ifndef CONSTANTS
  `define CONSTANTS
  `include "constants.vh"
`endif

module warper_segmented_top #(
    parameter SCORE_WIDTH = `DATA_OUT_WIDTH + 1
)(
    input  wire                       clk,
    input  wire                       rst,         

    // Original warper_top interface (unused loop_score inputs removed)
    input  wire                       start,
    input  wire                       init_sig,
    input  wire [`MAX_BONUS_WIDTH-1:0] ip_bonus,
    input  wire [`DATA_WIDTH-1:0]     query,
    input  wire [`DATA_WIDTH-1:0]     reference,

    output wire                       result,
    output wire signed [SCORE_WIDTH-1:0] loop_score_o,
    output wire                       loop_score_val,
    output wire                       done,
    output wire [`MAX_BONUS_WIDTH-1:0] loop_bonus_o,
    output wire                       loop_finish,

    // New segmentation interface
    input  wire [`SEG_ADDR_WIDTH-1:0] seg_index,
    input  wire                       seg_last_sample,

    // Boundary BRAM read interface
    input  wire                       boundary_rd_en,
    input  wire [`SEG_ADDR_WIDTH-1:0] boundary_rd_addr,
    output wire signed [SCORE_WIDTH-1:0] boundary_rd_data,

    // Optional visibility of end-of-segment boundary
    output wire                       boundary_out_valid,
    output wire signed [SCORE_WIDTH-1:0] boundary_out_value
);

    // ---------------------------------------------------------
    // Boundary write signals
    // ---------------------------------------------------------
    wire                       boundary_wr_en;
    wire [`SEG_ADDR_WIDTH-1:0] boundary_wr_addr;
    wire signed [SCORE_WIDTH-1:0] boundary_wr_data;

    // ---------------------------------------------------------
    // Segment-to-segment injected boundary registers
    // ---------------------------------------------------------
    reg signed [`DATA_OUT_WIDTH:0] init_loop_score_pre;
    reg signed [`DATA_OUT_WIDTH:0] init_loop_score_i;

    wire first_segment = (seg_index == 0);

   always @* begin
    if (first_segment) begin
        // true DTW start
        init_loop_score_pre = 0;
        init_loop_score_i   = 0;
    end else begin
        // resume DTW from boundary
        init_loop_score_pre = boundary_rd_data; // vertical dependency
        init_loop_score_i   = 0;                // horizontal reset
    end
end


    // ---------------------------------------------------------
    // Core SquiggleFilter tile
    // ---------------------------------------------------------
    warper_top u_core (
        .clk           (clk),
        .rst           (rst),
        .start         (start),
        .init_sig      (init_sig),
        .ip_bonus      (ip_bonus),

        .loop_score_pre(init_loop_score_pre),
        .loop_score_i  (init_loop_score_i),

        .query         (query),
        .reference     (reference),
        .result        (result),
        .loop_score_o  (loop_score_o),
        .loop_score_val(loop_score_val),
        .done          (done),
        .loop_bonus_o  (loop_bonus_o),
        .loop_finish   (loop_finish)
    );

    // ---------------------------------------------------------
    // Boundary export logic
    // ---------------------------------------------------------
    boundary_export_logic u_boundary_export (
        .clk               (clk),
        .rst_n             (~rst),
        .seg_index         (seg_index),
        .seg_last_sample   (seg_last_sample),
        .loop_score_val    (loop_score_val),
        .loop_score_o      (loop_score_o),
        .boundary_wr_en    (boundary_wr_en),
        .boundary_wr_addr  (boundary_wr_addr),
        .boundary_wr_data  (boundary_wr_data),
        .boundary_out_valid(boundary_out_valid),
        .boundary_out_value(boundary_out_value)
    );

    // ---------------------------------------------------------
    // Boundary buffer (BRAM)
    // ---------------------------------------------------------
    boundary_buffer u_boundary_buffer (
        .clk     (clk),
        .wr_en   (boundary_wr_en),
        .wr_addr (boundary_wr_addr),
        .wr_data (boundary_wr_data),
        .rd_en   (boundary_rd_en),
        .rd_addr (boundary_rd_addr),
        .rd_data (boundary_rd_data)
    );

endmodule
