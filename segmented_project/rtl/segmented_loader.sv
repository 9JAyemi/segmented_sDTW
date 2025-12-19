`include "constants.vh"

// ---------------------------------------------------------------------------
// Segmented Loader (FSM + counter)
// - Splits a long prefix into NUM_SEGMENTS segments of SEG_LEN samples each
// - Generates seg_start, seg_last_sample, seg_index
// - Streams samples into warper_top
// ---------------------------------------------------------------------------
module segmented_loader #(
    parameter SAMPLE_W = `DATA_WIDTH
)(
    input  wire                      clk,
    input  wire                      rst,

    // Start a new prefix
    input  wire                      start_prefix,

    // Input sample stream (from testbench or normalizer)
    input  wire                      sample_valid,
    input  wire [SAMPLE_W-1:0]       sample_data,
    input  wire                      sample_last,     // last sample of entire prefix

    // Out to warper_segmented_top
    output reg                       query_valid,
    output reg  [SAMPLE_W-1:0]       query_data,
    output reg                       seg_start,
    output reg                       seg_last_sample,
    output reg  [`SEG_ADDR_WIDTH-1:0] seg_index,

    // Loader finished
    output reg                       prefix_done
);

    localparam ST_IDLE = 2'd0,
               ST_RUN  = 2'd1,
               ST_DONE = 2'd2;

    reg [1:0] state, next_state;

    // Count position inside each segment
    reg [$clog2(`SEG_LEN):0] sample_cnt;

    //=======================================================================
    // State Machine
    //=======================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state      <= ST_IDLE;
            seg_index  <= 0;
            sample_cnt <= 0;
        end else begin
            state      <= next_state;

            if (state == ST_RUN && sample_valid) begin
                if (sample_cnt == `SEG_LEN-1 || sample_last)
                    sample_cnt <= 0;
                else
                    sample_cnt <= sample_cnt + 1;
            end

            if (state == ST_RUN && sample_valid &&
                (sample_cnt == `SEG_LEN-1 || sample_last))
                seg_index <= seg_index + 1;

            if (state == ST_IDLE && start_prefix) begin
                seg_index  <= 0;
                sample_cnt <= 0;
            end
        end
    end

    //=======================================================================
    // Next-state logic + output strobes
    //=======================================================================
    always @* begin
        next_state      = state;

        // defaults
        query_valid     = 1'b0;
        query_data      = sample_data;
        seg_start       = 1'b0;
        seg_last_sample = 1'b0;
        prefix_done     = 1'b0;

        case (state)
            ST_IDLE: begin
                if (start_prefix)
                    next_state = ST_RUN;
            end

            ST_RUN: begin
                if (sample_valid)
                    query_valid = 1'b1;

                // Pulse seg_start at beginning of each segment
                if (sample_valid && sample_cnt == 0)
                    seg_start = 1'b1;

                // Pulse seg_last_sample at end of each segment
                if (sample_valid &&
                   (sample_cnt == `SEG_LEN-1 || sample_last))
                    seg_last_sample = 1'b1;

                if (sample_last)
                    next_state = ST_DONE;
            end

            ST_DONE: begin
                prefix_done = 1'b1;
                if (!start_prefix)
                    next_state = ST_IDLE;
            end
        endcase
    end

endmodule
