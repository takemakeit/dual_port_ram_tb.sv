`timescale 1ns/1ps

module mem_dec (
  input  logic       mem_in1,
  input  logic       mem_in0,
  output logic [3:0] mem_out
);
  always_comb begin
    case ({mem_in1, mem_in0})
      2'b00: mem_out = 4'b0001;
      2'b01: mem_out = 4'b0010;
      2'b10: mem_out = 4'b0100;
      2'b11: mem_out = 4'b1000;
      default: mem_out = 4'b0000;
    endcase
  end
endmodule

module dual_mem #(
  parameter int RAM_WIDTH  = 64,
  parameter int RAM_DEPTH  = 1024,
  parameter int ADDR_SIZE  = 10
) (
  input  logic                   clk,
  input  logic                   wr_en,
  input  logic                   rd_en,
  input  logic [ADDR_SIZE-1:0]   wr_address,
  input  logic [ADDR_SIZE-1:0]   rd_address,
  input  logic [RAM_WIDTH-1:0]   data_in,
  output logic [RAM_WIDTH-1:0]   data_out
);
  logic [RAM_WIDTH-1:0] memory [0:RAM_DEPTH-1];

  // Write port
  always_ff @(posedge clk) begin
    if (wr_en) begin
      memory[wr_address] <= data_in;
    end
  end

  // Read port
  always_ff @(posedge clk) begin
    if (rd_en) begin
      data_out <= memory[rd_address];
    end
  end
endmodule

module ram_4096 #(
  parameter int RAM_WIDTH = 64,
  parameter int ADDR_SIZE = 12,
  parameter int BANK_ADDR = ADDR_SIZE - 2,
  parameter int BANK_DEPTH = 1 << BANK_ADDR
) (
  input  logic                  clk,
  input  logic                  read,
  input  logic                  write,
  input  logic [ADDR_SIZE-1:0]  wr_address,
  input  logic [ADDR_SIZE-1:0]  rd_address,
  input  logic [RAM_WIDTH-1:0]  data_in,
  output logic [RAM_WIDTH-1:0]  data_out
);
  logic [3:0]           wr_sel;
  logic [3:0]           rd_sel;
  logic [RAM_WIDTH-1:0] bank_dout [3:0];
  logic [1:0]           rd_bank_q;
  logic                 rd_valid_q;

  mem_dec u_wr_dec (
    .mem_in1 (wr_address[ADDR_SIZE-1]),
    .mem_in0 (wr_address[ADDR_SIZE-2]),
    .mem_out (wr_sel)
  );

  mem_dec u_rd_dec (
    .mem_in1 (rd_address[ADDR_SIZE-1]),
    .mem_in0 (rd_address[ADDR_SIZE-2]),
    .mem_out (rd_sel)
  );

  genvar g;
  generate
    for (g = 0; g < 4; g++) begin : gen_banks
      dual_mem #(
        .RAM_WIDTH (RAM_WIDTH),
        .RAM_DEPTH (BANK_DEPTH),
        .ADDR_SIZE (BANK_ADDR)
      ) u_bank (
        .clk        (clk),
        .wr_en      (write && wr_sel[g]),
        .rd_en      (read  && rd_sel[g]),
        .wr_address (wr_address[BANK_ADDR-1:0]),
        .rd_address (rd_address[BANK_ADDR-1:0]),
        .data_in    (data_in),
        .data_out   (bank_dout[g])
      );
    end
  endgenerate

  // Pipeline read bank select by 1 cycle to match registered bank_dout
  always_ff @(posedge clk) begin
    rd_valid_q <= read;
    if (read) begin
      rd_bank_q <= rd_address[ADDR_SIZE-1:ADDR_SIZE-2];
    end
  end

  always_comb begin
    if (rd_valid_q) begin
      data_out = bank_dout[rd_bank_q];
    end else begin
      data_out = 'z;
    end
  end
endmodule
