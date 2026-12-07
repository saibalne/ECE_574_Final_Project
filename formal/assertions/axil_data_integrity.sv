module axil_data_integrity #(
  parameter int ADDR_WIDTH = 8,
  parameter int DATA_WIDTH = 32,
  parameter int NUM_REGS   = 4
) (
  input logic                      aclk,
  input logic                      aresetn,

  // Write address channel
  input logic [ADDR_WIDTH-1:0]     s_axil_awaddr,
  input logic [2:0]                s_axil_awprot,
  input logic                      s_axil_awvalid,
  input logic                      s_axil_awready,

  // Write data channel
  input logic [DATA_WIDTH-1:0]     s_axil_wdata,
  input logic [DATA_WIDTH/8-1:0]   s_axil_wstrb,
  input logic                      s_axil_wvalid,
  input logic                      s_axil_wready,

  // Write response channel
  input logic [1:0]                s_axil_bresp,
  input logic                      s_axil_bvalid,
  input logic                      s_axil_bready,

  // Read address channel
  input logic [ADDR_WIDTH-1:0]     s_axil_araddr,
  input logic [2:0]                s_axil_arprot,
  input logic                      s_axil_arvalid,
  input logic                      s_axil_arready,

  // Read data channel
  input logic [DATA_WIDTH-1:0]     s_axil_rdata,
  input logic [1:0]                s_axil_rresp,
  input logic                      s_axil_rvalid,
  input logic                      s_axil_rready,

  input logic [DATA_WIDTH-1:0]     sym_reg,
  input logic [$clog2(NUM_REGS)-1:0] sym_addr
);

localparam logic [1:0] RESP_OKAY   = 2'b00;

localparam int STRB_WIDTH = DATA_WIDTH / 8;
localparam int ADDR_LSB   = $clog2(STRB_WIDTH);

logic ar_handshake, aw_handshake, w_handshake;
assign ar_handshake = s_axil_arvalid && s_axil_arready;
assign aw_handshake = s_axil_awvalid && s_axil_awready;
assign w_handshake = s_axil_wvalid && s_axil_wready;

logic [DATA_WIDTH-1:0] masked_wdata;
always_comb begin
    for (int i=0; i<DATA_WIDTH/8;i++) begin
        if(s_axil_wstrb[i])
            masked_wdata[i*8+:8] = s_axil_wdata[i*8+:8];
        else
            masked_wdata[i*8+:8] = sym_reg[i*8+:8];
    end
end

// Read data integrity assertion
property p_read_data_integrity;
    // a read from the correct address
    ar_handshake && (sym_addr == (s_axil_araddr >> ADDR_LSB))
    // will return the value from the write
    |=> s_axil_rdata == $past(sym_reg,1) && s_axil_rresp == RESP_OKAY && s_axil_rvalid;
endproperty
a_read_data_integrity: assert property (@(posedge aclk) disable iff (!aresetn) p_read_data_integrity);

// Write data integrity assertion
property p_write_data_integrity_short;
    logic [DATA_WIDTH-1:0] data;
    // a write to the correct address
    (aw_handshake && (sym_addr == (s_axil_awaddr >> ADDR_LSB))
    // Data is registered during handshake
    //and (w_handshake[->1],data=masked_wdata)
    && w_handshake,data=masked_wdata)
    // will store the value from the write in sym_reg
    |=> (!s_axil_bvalid || s_axil_bready)[->1] ##1 data == sym_reg && s_axil_bresp == RESP_OKAY && s_axil_bvalid;
endproperty
a_write_data_integrity_short: assert property (@(posedge aclk) disable iff (!aresetn) p_write_data_integrity_short);

bit open;

always_ff @(posedge aclk) begin
    if (!aresetn)
        open <= 0;
    else if (open && (w_handshake ^ aw_handshake))
        open <= 0;
    else if (!open && (w_handshake ^ aw_handshake))
        open <= 1;
end

// Similar but checks for a delayed w handshake
property p_write_data_integrity_long;
    logic [DATA_WIDTH-1:0] data;
    // a write to the correct address
    !open && aw_handshake && (sym_addr == (s_axil_awaddr >> ADDR_LSB)) && !w_handshake
    // Data is registered during handshake
    ##1 (w_handshake[->1],data=masked_wdata)
    // will store the value from the write in sym_reg
    |=> (!s_axil_bvalid || s_axil_bready)[->1] ##1 data == sym_reg && s_axil_bresp == RESP_OKAY && s_axil_bvalid;
endproperty
a_write_data_integrity_long: assert property (@(posedge aclk) disable iff (!aresetn) p_write_data_integrity_long);

endmodule
