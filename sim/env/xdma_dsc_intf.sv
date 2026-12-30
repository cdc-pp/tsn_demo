interface xdma_dsc_intf(input logic clk);

    wire [63:0] c2h_dst_addr;
    wire [63:0] c2h_src_addr;

    wire [63:0] h2c_dst_addr;
    wire [63:0] h2c_src_addr;

    wire [27:0] c2h_len;
    wire [27:0] h2c_len;

    logic[7:0]  c2h_sts=0;
    logic[7:0]  h2c_sts=0;

    wire        c2h_load;
    wire        h2c_load;

    logic       c2h_ready=1;
    logic       h2c_ready=1;

endinterface
