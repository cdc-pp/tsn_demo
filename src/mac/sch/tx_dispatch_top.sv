`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/03/27 11:43:23
// Design Name: 
// Module Name: top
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


module tx_dispatch_top(
input	 						i_sys_clk,
input	 						i_rstn, 
input	[7:0][31:0]        		idleslope,    
input	[7:0][31:0]        		hicredit,   
input	[7:0][31:0]        		locredit,
input   [7:0]         			cbs_enable, 

output	[7:0]					sendslope_info_raddr,
input	[31:0]					sendslope_info_rdata,
input	[7:0][31:0]				sendslope_default ,

input   [31:0]					gap_num ,   
input   [7 :0]					switch,   
input   [7 :0]					switch_cbs,   
input							cfg_done,   

mac_8user_intf.sink				sch_rx_axis,
mac_user_intf.source			sch_tx_axis		    
);	
	
wire	[7:0]		 			cbs_permit;
wire	[7:0]        			tx_req ;
wire 	[7:0]		 			tx_en;
wire	[31:0]					sendslope;
wire   	[15:0]         			wait_num;


generate 
genvar i;
for(i=0;i<8;i=i+1) begin : cbs_inst
cbs_top #(
	.chnl								(i									)
) u_cbs_top (
	.i_clk								(i_sys_clk							),
	.i_rstn                  			(i_rstn								),

	.tx_en								(tx_en								),
	.sendslope  						(sendslope 							),
	
	.idleslope  						(idleslope[i]						),
	.hicredit   						(hicredit[i]						),
	.locredit   						(locredit[i]						),
	
	.switch                  			(switch_cbs[i]						),
	.cbs_enable							(cbs_enable[i]						),
	
	.cbs_permit							(cbs_permit[i]						),
	
	.i_axis_tvalid						(sch_rx_axis.tvalid[i]				)
	);
end 
endgenerate

dispatch u_dispatch(
	.i_sys_clk							(i_sys_clk							),
	.i_rstn								(i_rstn								),
	
	.sch_rx_axis						(sch_rx_axis						),
	.sch_tx_axis						(sch_tx_axis						),

	.sendslope_info_raddr				(sendslope_info_raddr				),
	.sendslope_info_rdata				(sendslope_info_rdata				),
	.sendslope_default 					(sendslope_default 					),

	.tx_en 								(tx_en 								),
	.sendslope  						(sendslope 							),

	.cbs_permit							(cbs_permit							),
	.wait_num             				(gap_num							),
	.switch                 			(switch                 			),//门控�?�?
	.cfg_done               			(cfg_done               			)
);
endmodule
