`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/25 10:25:29
// Design Name: 
// Module Name: register_ctrl_wrapper
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module register_ctrl_wrapper#(
	parameter						ILA_ENA = 0
)(
	input                          	sys_clk			,
	input                          	net_clk			,
	input                          	sys_rst			,
	input                          	net_rst			,

	input 			                llc_conf_wren	,
	input 			[19:0]			llc_conf_waddr	,
	input 			[31:0]          llc_conf_wdata	,
	input 			                llc_conf_rden	,
	input 			[19:0]          llc_conf_raddr	,
	output 	logic 	[31:0]          llc_conf_rdata	,
	output 	logic 	                llc_conf_rvld	,

	output  logic	          		lb_pro_wren		,
	output  logic	[15:0]    		lb_pro_waddr	,
	output  logic	[31:0]    		lb_pro_wdata	,
	output  logic	          		lb_pro_rden		,
	output  logic	[15:0]    		lb_pro_raddr	,
	input  			[31:0]    		lb_pro_rdata	,
	input  							lb_pro_rvld		,

	output  logic	          		lb_mac_wren		,
	output  logic	[15:0]    		lb_mac_waddr	,
	output  logic	[31:0]    		lb_mac_wdata	,
	output  logic	          		lb_mac_rden		,
	output  logic	[15:0]    		lb_mac_raddr	,
	input  			[31:0]    		lb_mac_rdata	,
	input  							lb_mac_rvld		,
	
	output  logic	          		lb_phy_wren		,
	output  logic	[15:0]    		lb_phy_waddr	,
	output  logic	[31:0]    		lb_phy_wdata	,
	output  logic	          		lb_phy_rden		,
	output  logic	[15:0]    		lb_phy_raddr	,
	input  			[31:0]    		lb_phy_rdata	,
	input  							lb_phy_rvld
);
logic							lb_pro_rcs				;
logic							lb_net_rcs				;
logic							lb_mac_rcs				;
logic							lb_phy_rcs				;

logic 							lb_pcie2mac_wren		;
logic 							lb_pcie2mac_rden    	;
logic 							lb_pcie2mac_wren_d1		;
logic 							lb_pcie2mac_rden_d1 	;
logic							lb_pcie2mac_fifo_wren	;
logic							lb_pcie2mac_fifo_rden	;
logic			[73:0]			lb_pcie2mac_fifo_rdata	;
logic							lb_pcie2mac_fifo_empty	;

logic			[31:0]			lb_mac2pcie_fifo_rdata	;
logic							lb_mac2pcie_fifo_empty	;

logic				    		step					;
logic			[31:0]			lb_mac2pcie_rdata		;
logic							lb_mac2pcie_rvld		;

logic			          		lb_net_wren				;
logic			[19:0]    		lb_net_waddr			;
logic			[31:0]    		lb_net_wdata			;
logic			          		lb_net_rden				;
logic			[19:0]    		lb_net_raddr			;
logic			[31:0]    		lb_net_rdata			;
logic							lb_net_rvld				;

//______________________________________protocol__________________________________________________
//协议层，都是pcie时钟，无需时钟转换
assign 	lb_pro_wren	 	= (llc_conf_waddr[19:16] == 4'h1)? llc_conf_wren : 1'b0;
assign	lb_pro_waddr 	= llc_conf_waddr[15:0];
assign	lb_pro_wdata 	= llc_conf_wdata[31:0];
assign	lb_pro_rden 	= (llc_conf_raddr[19:16] == 4'h1)? llc_conf_rden : 1'b0;
assign 	lb_pro_rcs	 	= (llc_conf_raddr[19:16] == 4'h1)? 1'b1 : 1'b0;
assign	lb_pro_raddr 	= llc_conf_raddr[15:0];

always @(*)begin
	llc_conf_rdata = 32'b0;
	llc_conf_rvld  = 1'b0;
	case({lb_net_rcs,lb_pro_rcs})
		2'b01 : begin llc_conf_rdata 	= lb_pro_rdata; llc_conf_rvld  = lb_pro_rvld;end
		2'b10 : begin llc_conf_rdata 	= lb_mac2pcie_rdata; llc_conf_rvld  = lb_mac2pcie_rvld;end
		default: begin llc_conf_rdata 	= 32'b0; llc_conf_rvld = 1'b0;end
	endcase
end

//______________________________________lb_mac与lb_phy转换成lb_net__________________________________________________

// assign 	lb_mac_wren	 	= (lb_net_waddr[19:16] == 4'h2)? lb_net_wren : 1'b0;
// assign	lb_mac_waddr 	= lb_net_waddr[15:0];
// assign	lb_mac_wdata 	= lb_net_wdata[31:0];
assign	lb_mac_rden 	= (lb_net_raddr[19:16] == 4'h2)? lb_net_rden : 1'b0;
assign 	lb_mac_rcs	 	= (lb_net_raddr[19:16] == 4'h2)? 1'b1 : 1'b0;
assign	lb_mac_raddr 	= lb_net_raddr[15:0];
always@(posedge net_clk) begin
	lb_mac_wren	 	<= (lb_net_waddr[19:16] == 4'h2)? lb_net_wren : 1'b0;
	lb_mac_waddr 	<= lb_net_waddr[15:0];
	lb_mac_wdata 	<= lb_net_wdata[31:0];
end

// assign 	lb_phy_wren	 	= (lb_net_waddr[19:16] == 4'h3)? lb_net_wren : 1'b0;
// assign	lb_phy_waddr 	= lb_net_waddr[15:0];
// assign	lb_phy_wdata 	= lb_net_wdata[31:0];
assign	lb_phy_rden 	= (lb_net_raddr[19:16] == 4'h3)? lb_net_rden : 1'b0;
assign 	lb_phy_rcs	 	= (lb_net_raddr[19:16] == 4'h3)? 1'b1 : 1'b0;
assign	lb_phy_raddr 	= lb_net_raddr[15:0];
always@(posedge net_clk) begin
	lb_phy_wren	 		<= (lb_net_waddr[19:16] == 4'h3) ? lb_net_wren : 1'b0;
	lb_phy_waddr 		<= lb_net_waddr[15:0];
	lb_phy_wdata 		<= lb_net_wdata[31:0];
end

always @(*)begin
	lb_net_rdata = 32'b0;
	lb_net_rvld  = 1'b0;
	case({lb_phy_rcs,lb_mac_rcs})
		2'b01 : begin lb_net_rdata 	= lb_mac_rdata; lb_net_rvld  = lb_mac_rvld;end
		2'b10 : begin lb_net_rdata 	= lb_phy_rdata; lb_net_rvld  = lb_phy_rvld;end
		default: begin lb_net_rdata 	= 32'b0; lb_net_rvld = 1'b0;end
	endcase
end

//_______________________________________mac______________________________________________________
//mac与phy层，时钟为net_clk,需做时钟域转换

assign lb_pcie2mac_wren 	= (llc_conf_waddr[19:16] == 4'h2 || llc_conf_waddr[19:16] == 4'h3)? llc_conf_wren : 1'b0;
assign lb_net_rcs	 		= (llc_conf_raddr[19:16] == 4'h2 || llc_conf_raddr[19:16] == 4'h3)? 1'b1 : 1'b0;
assign lb_pcie2mac_rden 	= (llc_conf_raddr[19:16] == 4'h2 || llc_conf_raddr[19:16] == 4'h3)? llc_conf_rden : 1'b0;
assign lb_pcie2mac_fifo_wren= ({lb_pcie2mac_wren_d1,lb_pcie2mac_wren} == 2'b01) || ({lb_pcie2mac_rden_d1,lb_pcie2mac_rden} == 2'b01);
assign lb_pcie2mac_fifo_rden= (step == 1'b1);

always @(posedge sys_clk)begin

	lb_mac2pcie_rvld <= (lb_mac2pcie_fifo_empty == 1'b0);
	if( lb_mac2pcie_fifo_empty == 1'b0 )
		lb_mac2pcie_rdata <= lb_mac2pcie_fifo_rdata;
	else
		lb_mac2pcie_rdata <= lb_mac2pcie_rdata;
end


always @(posedge sys_clk)begin
	if(sys_rst)begin
		lb_pcie2mac_wren_d1	<= 1'b0;
		lb_pcie2mac_rden_d1	<= 1'b0;
	end
	else begin
		lb_pcie2mac_wren_d1	<= lb_pcie2mac_wren;
		lb_pcie2mac_rden_d1	<= lb_pcie2mac_rden;
	end
end

always @(posedge net_clk)begin
	if(net_rst)begin
		step 				<= 1'b0;
		lb_net_wren 		<= 1'b0;
		lb_net_waddr 		<= 19'd0;
		lb_net_wdata 		<= 32'd0;
		lb_net_rden 		<= 1'b0;
		lb_net_raddr 		<= 19'd0;
	end
	else begin
		case(step)
			1'b0:begin
				lb_net_wren 		<= 1'b0;
				lb_net_rden 		<= 1'b0;
				if(	lb_pcie2mac_fifo_empty == 1'b0 )begin //pcie的读写指令、地址与写数据
					step 			<= 1'b1;
					lb_net_raddr 	<= lb_pcie2mac_fifo_rdata[71:52];
					lb_net_waddr 	<= lb_pcie2mac_fifo_rdata[51:32];
					lb_net_wdata 	<= lb_pcie2mac_fifo_rdata[31:0];
				end
				else
					step <= 1'b0;
			end
			1'b1: 
			begin 
				step 				<= 1'b0; 
				lb_net_rden 		<= lb_pcie2mac_fifo_rdata[73];
				lb_net_wren 		<= lb_pcie2mac_fifo_rdata[72];
			end
		endcase
	end
end

afifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (74                           		),
    .READ_DATA_WIDTH            (74                           		),
    .FIFO_WRITE_DEPTH           (16                            		),
    .PROG_FULL_THRESH           (11                            		)
)u_lb_pcie2mac_fifo_mod(
    .rst                        (sys_rst                        	),
    .wr_clk                     (sys_clk                       		),
    .rd_clk                     (net_clk                       		),
    .din                        ({lb_pcie2mac_rden,lb_pcie2mac_wren,llc_conf_raddr[19:0],llc_conf_waddr[19:0],llc_conf_wdata}),
    .wr_en                      (lb_pcie2mac_fifo_wren				),
    .rd_en                      (lb_pcie2mac_fifo_rden		    	),
    .dout                       (lb_pcie2mac_fifo_rdata				),
    .full                       (									),
    .almost_full                (									),
    .empty                      (lb_pcie2mac_fifo_empty	        	),
    .almost_empty               (									),
    .prog_full                  (				             		),
    .rd_data_count              (									),
    .wr_data_count              (									),
    .wr_rst_busy                (									),
    .rd_rst_busy                (									)
);

afifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (32                           		),
    .READ_DATA_WIDTH            (32                           		),
    .FIFO_WRITE_DEPTH           (16                            		),
    .PROG_FULL_THRESH           (11                            		)
)u_lb_mac2pcie_fifo_mod(
    .rst                        (net_rst                        	),
    .wr_clk                     (net_clk                       		),
    .rd_clk                     (sys_clk                       		),
    .din                        (lb_net_rdata						),
    .wr_en                      (lb_net_rvld						),
    .rd_en                      (1'b1 					    		),
    .dout                       (lb_mac2pcie_fifo_rdata				),
    .full                       (									),
    .almost_full                (									),
    .empty                      (lb_mac2pcie_fifo_empty	        	),
    .almost_empty               (									),
    .prog_full                  (				             		),
    .rd_data_count              (									),
    .wr_data_count              (									),
    .wr_rst_busy                (									),
    .rd_rst_busy                (									)
);

`ifndef SIM_MOD
	generate
		if(ILA_ENA)begin
			ila_register_top u_ila_register_top(
				.clk	(sys_clk			),	
				.probe0	(llc_conf_wren		),  //[0]
				.probe1	(llc_conf_waddr		),  //[19:0]
				.probe2	(llc_conf_wdata		),  //[31:0]
				.probe3	(llc_conf_rden		),  //[0]
				.probe4	(llc_conf_raddr		),  //[19:0]
				.probe5	(llc_conf_rdata		),  //[31:0]
				.probe6	(llc_conf_rvld		)   //[0]
			);           	
		end
	endgenerate
`endif
 

endmodule
