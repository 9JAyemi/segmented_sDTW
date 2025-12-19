//////////////////////////////////////////////////////////////////////////////////
// Company: UofM
// Engineer: Harisankar Sadasivan
// 
// Create Date: 11/01/2020 10:45:14 PM
// Design Name: SquAl
// Module Name: mad_finder
// Project Name: SquAl
// Target Devices: FPGA
// Tool Versions: 
// Description: finds mad from input signal
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
`ifndef CONSTANTS
   `define CONSTANTS
   `include "constants.vh"
`endif  
`timescale 1ns / 1ns

module mad_finder(
    input rst,
    input clk,
    input rd_done,
    input [`IP_DATA_WIDTH-1:0] in_sample,
    input in_sample_valid,
    input last_sample_in,
    input logic [`IP_DATA_WIDTH-1:0] mean,
    input logic mean_valid,

    output logic [`IP_DATA_WIDTH-1:0] out_mad,
    output logic out_mad_valid

);

wire [`IP_DATA_WIDTH-1:0] tmp_wire1, tmp_wire2;
wire [18:0] mad_sum_w; //IP specific
wire [`IP_DATA_WIDTH-1:0] sub3;
logic [`SUM_ACC_OP-1:0] mad_sum, mad_sum_tmp;
logic sclr,sclr_tmp;
logic mad_en;
logic accumulated_sum_valid,accumulated_sum_valid_tmp,out_mad_valid1,tmp1,tmp2;



assign tmp_wire1=in_sample>mean?in_sample:mean;
assign tmp_wire2=in_sample>mean?mean:in_sample;

//subtract to find delta between mean and sample
c_addsub_1 SUB3 (
  .A({1'd0,tmp_wire1}),        // input wire [7 : 0] A
  .B({1'd0,tmp_wire2}),        // input wire [7 : 0] B
  .CLK(clk),    // input wire CLK
  .CE(in_sample_valid),      // input wire CE
  .SCLR(!in_sample_valid || rst),  // input wire SCLR
  .S(sub3)        // output wire [8 : 0] S
);

//accumulate the delta 
c_accum_1 mad_ac (
  .B(sub3),        // input wire [7 : 0] B
  .CLK(clk),    // input wire CLK
  .CE(mad_en),      // input wire CE
  .Q(mad_sum_w),        // output wire [20 : 0] Q
  .SCLR(sclr_tmp)
);
//assign mad_sum_w=mad_sum_w+sub3;
always_comb begin
  mad_en=mean_valid;  
  sclr_tmp= ~mad_en&&rd_done || rst;
end
assign mad_sum = mad_sum_w[`SUM_ACC_OP-1:0];
assign accumulated_sum_valid=tmp2;
wire [16+`SUM_ACC_OP-1:0] out_mad_w; //IP Specific
//divide by query length to find MAD
div_gen_0 mad_DIV1 (
      .aclk(clk),                                       // input wire aclk
      .s_axis_divisor_tvalid(accumulated_sum_valid),    // input wire s_axis_divisor_tvalid
      .s_axis_divisor_tdata({7'd0,9'd`QUERY_LEN}),      // input wire [9 : 0] s_axis_divisor_tdata
      .s_axis_dividend_tvalid(accumulated_sum_valid),  // input wire s_axis_dividend_tvalid
      .s_axis_dividend_tdata({5'd0,mad_sum}),    // input wire [21 : 0] s_axis_dividend_tdata
      .m_axis_dout_tvalid(out_mad_valid1),          // output wire m_axis_dout_tvalid
      .m_axis_dout_tdata(out_mad_w)             // output wire [37 : 0] m_axis_dout_tdata
);

always_ff@(posedge clk) begin //{

  if(rst) begin
   

    out_mad<=0;
    out_mad_valid<=0; 
    tmp1<=0;
    tmp2<=0;
 
   
  end
  else begin //{
    
          
    if(rd_done)  begin
      tmp1<=rd_done;
     
    end
    tmp2<=tmp1;
   
    sclr<=sclr_tmp;

    if(out_mad_valid1) begin
      out_mad<=out_mad_w[15+`IP_DATA_WIDTH:16];
      out_mad_valid<=out_mad_valid1;
    end
  
  end //}
end //}

endmodule : mad_finder
