`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/03/24 15:23:33
// Design Name: 
// Module Name: cbs_top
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


module cbs_top #(
	parameter					chnl = 0 
)(
input                    		i_clk,
input                       	i_rstn,
// cpu cfg 
input  [31:0]   				idleslope,			// credit increase rate ; idleslope > 0 
input  [31:0]   				hicredit,			// upper bound value    ; max credit and hicredit  > 0
input  [31:0]   				locredit,			// lower bound value    ; min credit and locredit  < 0

input  [7:0]					tx_en,
input  [31:0]					sendslope,

input             				switch,
input             				cbs_enable,
output			 				cbs_permit,
input 			 				i_axis_tvalid         
);

reg  [33:0]        		 		credit;
wire [33:0]						MAX_CREDIT;
wire [33:0]						ZERO_CREDIT;

assign MAX_CREDIT 	= 	hicredit + locredit ;
assign ZERO_CREDIT 	= 	locredit ;
assign cbs_permit 	= 	((cbs_enable == 1)&& ((credit + idleslope ) < ZERO_CREDIT)) ? 0 : 1;

always @(posedge i_clk , negedge i_rstn) begin 
    if(i_rstn == 1'b0) begin 
        credit <= 'd0         ;
    end  
	else begin 
		if( tx_en[chnl] )begin	
			if(sendslope[31])
				credit	<=	credit + sendslope[30:0] ;
			else begin 
				credit	<= ( credit < sendslope[30:0] ) ? 0 : (credit - sendslope[30:0]); 
			end
		end 
		else if( switch ) begin 
			if((tx_en != 0) & i_axis_tvalid)
				credit <= ((credit+idleslope) >= MAX_CREDIT) ? MAX_CREDIT : credit + idleslope ;
			else 
				credit <= ((credit+idleslope) >= ZERO_CREDIT ) ? ZERO_CREDIT : credit + idleslope ;
		end
		else if(credit > ZERO_CREDIT) //关闭门时，信用清零
			credit	<=	ZERO_CREDIT ;
		else 
			credit 	<=	credit ;
	end
end

endmodule
