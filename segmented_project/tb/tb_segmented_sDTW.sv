`timescale 1ns/1ps
`include "../rtl/constants.vh"

module tb_segmented_sdtw;

    // ============================================================
    // EXPERIMENT PARAMETERS
    // ============================================================
    parameter signed [`DATA_OUT_WIDTH:0] DTW_THRESHOLD = 32'sd3000;
    localparam int PIPELINE_DRAIN = 64;
    localparam int NUM_QUERIES    = 20;   // number of queries per prefix
    localparam int AMBIG_LEN = 32;   // how long prefix looks like a true match
    localparam int MAX_CYC =
    (`CNTR_STOP * (`MAX_LOOP_CNT + 2)) + 5000;


    // Accuracy counters
    int total_runs;
    int correct_cnt;
    int false_pos_cnt;
    int false_neg_cnt;

    logic golden_match;
    logic segmented_match;
    logic done_golden;
    logic done_seg;

    real accuracy;
    real fpr;
    real fnr;

    logic start_seg_pulse;
    logic start_seg_level;

    // ============================================================
    // Clock / Reset
    // ============================================================
    logic clk = 0;
    always #5 clk = ~clk;

    logic rst;
    logic init_sig_tb;

    // ============================================================
    // Datasets
    // ============================================================
    int ref_mem   [0:15];
    int query_mem [0:1023];

    int ref_len;
    int query_len;

    logic [`DATA_WIDTH-1:0] drv_reference;
    logic [`DATA_WIDTH-1:0] drv_query;

    // ============================================================
    // Golden DUT
    // ============================================================
    logic start_golden;
    logic golden_loop_score_val;

    logic signed [`DATA_OUT_WIDTH:0] golden_loop_score_o;
    logic signed [`DATA_OUT_WIDTH:0] golden_loop_score_i;
    logic signed [`DATA_OUT_WIDTH:0] golden_loop_score_pre;

    warper_top u_golden (
        .clk(clk),
        .rst(rst),
        .start(start_golden),
        .init_sig(init_sig_tb),
        .ip_bonus('0),
        .loop_score_pre(golden_loop_score_pre),
        .loop_score_i(golden_loop_score_i),
        .query(drv_query),
        .reference(drv_reference),
        .result(),
        .loop_score_o(golden_loop_score_o),
        .loop_score_val(golden_loop_score_val),
        .done(done_golden),
        .loop_bonus_o(),
        .loop_finish()
    );

    // ============================================================
    // Segmented DUT
    // ============================================================
    logic start_seg;
    logic seg_start, seg_last_sample;
    logic [`SEG_ADDR_WIDTH-1:0] seg_index;

    logic loader_valid;
    logic [`DATA_WIDTH-1:0] loader_sample;
    logic loader_sample_last;

    logic signed [`DATA_OUT_WIDTH:0] seg_loop_score_o;
    logic seg_loop_score_val;

    segmented_loader u_loader (
        .clk(clk),
        .rst(rst),
        .start_prefix(start_seg_pulse),
        .sample_valid(loader_valid),
        .sample_data(loader_sample),
        .sample_last(loader_sample_last),
        .query_valid(),
        .query_data(),
        .seg_start(seg_start),
        .seg_last_sample(seg_last_sample),
        .seg_index(seg_index),
        .prefix_done()
    );

    wire boundary_rd_en_w = seg_start && (seg_index != '0);
    wire [`SEG_ADDR_WIDTH-1:0] boundary_rd_addr_w =
        (seg_index == '0) ? '0 : (seg_index - 1'b1);

    warper_segmented_top u_segmented (
        .clk(clk),
        .rst(rst),
        .start(start_seg_level),
        .init_sig(init_sig_tb),
        .ip_bonus('0),
        .query(loader_sample),
        .reference(drv_reference),

        .result(),
        .loop_score_o(seg_loop_score_o),
        .loop_score_val(seg_loop_score_val),
        .done(done_seg),
        .loop_bonus_o(),
        .loop_finish(),

        .seg_index(seg_index),
        .seg_last_sample(seg_last_sample),

        .boundary_rd_en(boundary_rd_en_w),
        .boundary_rd_addr(boundary_rd_addr_w),
        .boundary_rd_data(),
        .boundary_out_valid(),
        .boundary_out_value()
    );

    // ============================================================
    // Score capture
    // ============================================================
    logic signed [`DATA_OUT_WIDTH:0] golden_score_latched;
    logic signed [`DATA_OUT_WIDTH:0] seg_score_latched;

    always_ff @(posedge clk) begin
        if (rst) begin
            golden_score_latched <= 0;
            seg_score_latched    <= 0;
        end else begin
            if (golden_loop_score_val)
                golden_score_latched <= golden_loop_score_o;
            if (seg_loop_score_val)
                seg_score_latched <= seg_loop_score_o;
        end
    end

    // ============================================================
    // Latency counter (kept as-is, but we won't use it for prefix latency)
    // ============================================================
    int segmented_cycles;
    logic segmented_active;

    always_ff @(posedge clk) begin
        if (rst) begin
            segmented_cycles <= 0;
            segmented_active <= 0;
        end else begin
            if (start_seg) segmented_active <= 1'b1;
            if (segmented_active) segmented_cycles++;
        end
    end

    // ============================================================
    // Helpers
    // ============================================================
    function automatic bit is_known(input logic signed [`DATA_OUT_WIDTH:0] v);
        return !$isunknown(v);
    endfunction

    task automatic reset_run_state;
        segmented_cycles = 0;
        segmented_active = 0;

        total_runs    = 0;
        correct_cnt   = 0;
        false_pos_cnt = 0;
        false_neg_cnt = 0;

        loader_valid = 0;
        start_golden = 0;
        start_seg    = 0;
    endtask

    // ============================================================
    // File loading
    // ============================================================
    task automatic load_ref(string fname);
        int fd, val, i = 0;
        fd = $fopen(fname, "r");
        while (!$feof(fd)) begin
            void'($fscanf(fd, "%d\n", val));
            ref_mem[i++] = val;
        end
        ref_len = i;
        $fclose(fd);
    endtask

    task automatic load_query(string fname);
        int fd, val, i = 0;
        fd = $fopen(fname, "r");
        while (!$feof(fd)) begin
            void'($fscanf(fd, "%d\n", val));
            query_mem[i++] = val;
        end
        query_len = i;
        $fclose(fd);
    endtask

    // ============================================================
    // Run one query (match or non-match)
    // ============================================================
    logic seg_prefix_latched;
    logic signed [`DATA_OUT_WIDTH:0] seg_score_at_prefix;

    // >>> FIX #1: explicit prefix-decision latency capture (cycles-to-decision)
    int seg_latency_at_prefix;

task automatic run_query(
    input int prefix_len,
    input bit make_non_match
);
    int qi = 0;
    int ri = 0;
    int segpos = 0;
    int cycles = 0;

    // ============================================================
    // 0) Clear TB-side state (NO per-query rst)
    // ============================================================
    segmented_cycles     = 0;
    segmented_active     = 0;
    golden_score_latched = '0;
    seg_score_latched    = '0;

    seg_prefix_latched   = 1'b0;
    seg_score_at_prefix  = '0;

    // >>> FIX #2: reset latency marker per query
    seg_latency_at_prefix = -1;

    // ============================================================
    // 1) INIT PHASE (load query into PE chain)
    // ============================================================
    init_sig_tb      = 1'b1;

    start_golden     = 1'b0;
    start_seg_level  = 1'b0;
    start_seg_pulse  = 1'b0;

    loader_valid       = 1'b0;
    loader_sample_last = 1'b0;

    // feed QUERY_LEN samples during init
    for (int i = 0; i < `QUERY_LEN; i++) begin
        @(posedge clk);

        drv_query     = query_mem[i % query_len];
        drv_reference = '0;

        golden_loop_score_i = drv_query;

        loader_valid       = 1'b1;
        loader_sample      = drv_query;
        loader_sample_last = ((i % `SEG_LEN) == (`SEG_LEN-1));
    end

    @(posedge clk);
    loader_valid       = 1'b0;
    loader_sample_last = 1'b0;

    // drop init before compute
    init_sig_tb = 1'b0;
    @(posedge clk);

    // ============================================================
    // 2) START COMPUTE
    // ============================================================
    start_golden    <= 1'b1;   // level
    start_seg_level <= 1'b1;   // level
    start_seg_pulse <= 1'b1;   // 1-cycle pulse to loader

    @(posedge clk);
    start_seg_pulse <= 1'b0;

    // ============================================================
    // 3A) Stream until we latch PREFIX score (segmented latency point)
    // ============================================================
    cycles = 0;
    while (!seg_prefix_latched && cycles < MAX_CYC) begin
        @(posedge clk);
        // NOTE: keep posedge; this line was a typo guard in some editors
    end

    cycles = 0;
    while (!seg_prefix_latched && cycles < MAX_CYC) begin
        @(posedge clk);
        cycles++;

        drv_reference = ref_mem[ri % ref_len];

        if (!make_non_match) begin
            drv_query = query_mem[qi % query_len];
        end else begin
            if (cycles < prefix_len)
                drv_query = query_mem[qi % query_len];
            else
                drv_query = query_mem[qi % query_len]
                            + 20
                            + ((cycles - prefix_len) >> 1);
        end

        golden_loop_score_i = drv_query;

        loader_valid       = 1'b1;
        loader_sample      = drv_query;
        loader_sample_last = (segpos == `SEG_LEN-1);

        // Latch segmented score after prefix + drain when output is valid
        if (!seg_prefix_latched &&
            (cycles >= (prefix_len + PIPELINE_DRAIN)) &&
            seg_loop_score_val) begin
            seg_score_at_prefix = seg_loop_score_o;
            seg_prefix_latched  = 1'b1;

            // >>> FIX #3: capture the decision latency right here
            seg_latency_at_prefix = cycles;
        end

        qi++;
        ri++;
        segpos = (segpos + 1) % `SEG_LEN;

        if (cycles % 5000 == 0)
            $display("[TB] (prefix) cyc=%0d latched=%0b dg=%0b",
                     cycles, seg_prefix_latched, done_golden);
    end

    if (!seg_prefix_latched) begin
        $display("[TB][WARN] PREFIX TIMEOUT (no seg latch): cycles=%0d dg=%0b ds=%0b",
                 cycles, done_golden, done_seg);
    end

    // ============================================================
    // 3B) Continue streaming until GOLDEN done (ground truth),
    //     but do NOT re-measure latency here.
    // ============================================================
    cycles = 0;
    while (!done_golden && cycles < MAX_CYC) begin
        @(posedge clk);
        cycles++;

        drv_reference = ref_mem[ri % ref_len];

        if (!make_non_match) begin
            drv_query = query_mem[qi % query_len];
        end else begin
            if (cycles < prefix_len)
                drv_query = query_mem[qi % query_len];
            else
                drv_query = query_mem[qi % query_len]
                            + 20
                            + ((cycles - prefix_len) >> 1);
        end

        golden_loop_score_i = drv_query;

        // segmented path can keep receiving data, harmless
        loader_valid       = 1'b1;
        loader_sample      = drv_query;
        loader_sample_last = (segpos == `SEG_LEN-1);

        qi++;
        ri++;
        segpos = (segpos + 1) % `SEG_LEN;

        if (cycles % 20000 == 0)
            $display("[TB] (golden) cyc=%0d dg=%0b", cycles, done_golden);
    end

    if (!done_golden)
        $display("[TB][WARN] GOLDEN TIMEOUT: cycles=%0d", cycles);

    // ============================================================
    // 4) STOP
    // ============================================================
    @(posedge clk);
    loader_valid     <= 1'b0;
    start_golden     <= 1'b0;
    start_seg_level  <= 1'b0;
endtask


function automatic signed [`DATA_OUT_WIDTH:0]
normalize_score(
    input signed [`DATA_OUT_WIDTH:0] score,
    input int len
);
    normalize_score = score / len;
endfunction




    // ============================================================
    // Main experiment
    // ============================================================
    initial begin
        string base =
        "C:/Users/abiol/ece580/SquiggleFilter/design/verilog_v2/verilog_v2.srcs/sources_1/new/segmented_project/tb/tiny_examples/";

        rst = 1;
        repeat (5) @(posedge clk);
        rst = 0;

        load_ref({base,"tiny_ref_long.txt"});
        load_query({base,"tiny_rawA_long.txt"});

        $display("\n=================================================");
        $display(" SEGMENTED DTW ACCURACY vs LATENCY SWEEP");
        $display(" DTW_THRESHOLD = %0d", DTW_THRESHOLD);
        $display(" PIPELINE_DRAIN = %0d", PIPELINE_DRAIN);
        $display(" QUERY_LEN = %0d", query_len);
        $display(" SEG_LEN   = %0d", `SEG_LEN);
        $display(" REF_LEN   = %0d", ref_len);
        $display("=================================================\n");

        $display("PREFIX, LATENCY_CYC, ACC, FPR, FNR");

        for (int prefix = `SEG_LEN; prefix <= (`SEG_LEN*32); prefix *= 2) begin
            int lat_sum;
            int lat_cnt;
            int lat_avg;

            lat_sum = 0;
            lat_cnt = 0;
            lat_avg = -1;

            reset_run_state();

            for (int q = 0; q < NUM_QUERIES; q++) begin
                run_query(prefix, q[0]);

                // accumulate latency ONLY if we latched it
                if (seg_latency_at_prefix >= 0) begin
                    lat_sum += seg_latency_at_prefix;
                    lat_cnt++;
                end

                golden_match =
                    is_known(golden_score_latched) &&
                    (normalize_score(golden_score_latched, ref_len) <= DTW_THRESHOLD);

                segmented_match =
                    seg_prefix_latched &&
                    is_known(seg_score_at_prefix) &&
                    (normalize_score(seg_score_at_prefix, prefix) <= DTW_THRESHOLD);

                total_runs++;

                if (golden_match == segmented_match)
                    correct_cnt++;
                else if (!golden_match && segmented_match)
                    false_pos_cnt++;
                else
                    false_neg_cnt++;

                $display("DBG p=%0d q=%0d nm=%0b g=%0d s=%0d lat=%0d",
                         prefix, q, q[0],
                         golden_score_latched,
                         seg_score_latched,
                         seg_latency_at_prefix);
            end

            accuracy = real'(correct_cnt)   / total_runs;
            fpr      = real'(false_pos_cnt) / total_runs;
            fnr      = real'(false_neg_cnt) / total_runs;

            if (lat_cnt > 0) lat_avg = lat_sum / lat_cnt;
            else             lat_avg = -1;

            // >>> FIX #4: report PREFIX decision latency, not segmented_cycles
            $display("%0d, %0d, %0.3f, %0.3f, %0.3f",
                     prefix,
                     lat_avg,
                     accuracy,
                     fpr,
                     fnr);
        end

        $finish;
    end

endmodule
