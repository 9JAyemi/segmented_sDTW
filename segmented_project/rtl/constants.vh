
//////////////////////////////////////////////////////////////////////////////////
// Company: UofM
// Engineer: Harisankar Sadasivan
// 
// Create Date: 11/01/2020 10:45:14 PM
// Design Name: SquAl
// Module Name: constants
// Project Name: SquAl
// Target Devices: FPGA
// Tool Versions: 
// Description: constants defined for the project
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

//independent defines, tunable params before synthesis
//synthesis defines
//`define SYNTH //defined for synthesizing the design with appropirate wrappers enabled.
//=====================================================//
//warper defines
`define DATA_WIDTH 8 // need to re-configure IP's too if this change
`define IP_DATA_WIDTH 10
`ifdef SYNTH
    `define QUERY_LEN 2 // array size
    `define REF_MAX_LEN 60000
    `define READ_LEN 4  //input read size should be a multiple of query length!!!!!!!!!!
    `define MAX_LOOP_CNT `READ_LEN/`QUERY_LEN // no of loop iterations needed
    `define NO_OF_TILES 5 // lets try 4 or 5 based on clock, lines 13 & 14 are dependent on this, will only change the tiles_top and normalizer_wrapper wrappers.
    `define REF_IP_LINES $floor(`NO_OF_TILES/2)+`NO_OF_TILES%2
    `define NO_OF_NORMALIZERS `NO_OF_TILES
`else
    `define QUERY_LEN 100// number of PE's; higher values may result in higher sim times
    `define REF_MAX_LEN 59806 //length of covid forwad and backward current reference
    `define READ_LEN `QUERY_LEN  //input read size; set to same value as DRAM is disconnected for writeback.
    `define MAX_LOOP_CNT `READ_LEN/`QUERY_LEN // no of loop iterations needed
`endif
`define BRAM_ADDR_WIDTH `DATA_WIDTH
//=====================================================//
//V2 modifications for bonus scoring
`define MAX_BONUS_WIDTH 7
`define MAX_BONUS 80
`define BONUS 8

`define DTW_THRESHOLD 165

//normalizer defines
`define NORM_DIV1_DIVISOR 8
`define NORM_DIV1_DIVIDEND 13
`define MAD_SHIFT_SCALE $clog2((2**`DATA_WIDTH))-$clog2((2*`NORM_DIV1_DIVISOR))
`define MAX_TVAL_SCALED `DATA_WIDTH*(2**`DATA_WIDTH/(2*`NORM_DIV1_DIVISOR))
`define MIN_TVAL_SCALED -1*`DATA_WIDTH*(2**`DATA_WIDTH/(2*`NORM_DIV1_DIVISOR))

//=====================================================//
//dependent defines

`define CNTR_STOP `QUERY_LEN+`REF_MAX_LEN
`define REF_SIZE_BITS ($clog2(`REF_MAX_LEN))
`define QUERY_SIZE_BITS ($clog2(`QUERY_LEN))
`define MAX_IP_VAL {`IP_DATA_WIDTH{1'b1}}
`define LOOP_CNTR_BITS $clog2(`MAX_LOOP_CNT)+1
`define NORM_SHIFTER_OP (`MAD_SHIFT_SCALE+`IP_DATA_WIDTH)

`define DATA_OUT_WIDTH ($clog2(`MAX_IP_VAL*`REF_MAX_LEN))
`define MAX_VAL {`DATA_OUT_WIDTH{1'b1}} //max val for output
`define CNTR_BITS ($clog2(`QUERY_LEN)+$clog2(`REF_MAX_LEN)+2)
`define BRAM_Q_ADR_WIDTH $clog2(`READ_LEN)

`define SUM_ACC_OP $clog2(`QUERY_LEN*`MAX_IP_VAL)
`define IP_BIT_WDTH_ADJUST_TB `DATA_OUT_WIDTH -`DATA_WIDTH+1
//`define MAX_VAL 15
//=====================================================//
// =====================================================
// SEGMENTED DTW PARAMETERS
// =====================================================

// Length of one segment (number of query samples per segment)
`define SEG_LEN 4
// ↑ You are sweeping prefix = SEG_LEN, 2*SEG_LEN, 4*SEG_LEN, ...

// Number of segments supported
`define NUM_SEGMENTS 64
// ↑ Must be >= (max_prefix / SEG_LEN)

// Address width for segment index
`define SEG_ADDR_WIDTH 6
// clog2(NUM_SEGMENTS) → hard-coded for Vivado safety

// Boundary RAM depth
`define BOUNDARY_DEPTH `NUM_SEGMENTS

// Boundary RAM address width
`define BOUNDARY_ADDR_WIDTH `SEG_ADDR_WIDTH
