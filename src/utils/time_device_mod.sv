`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/05/20 10:29:42
// Design Name: 
// Module Name: time_device_mod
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


module time_device_mod(                 
	input 							sys_clk			,  
	input 							clk100mhz		,   	
    input 							sys_rst         ,          

    output 	logic	[15:0]			year            ,          
    output 	logic	[7:0]			month           ,          
    output 	logic	[7:0]			day             ,          
    output 	logic	[7:0]			hour            ,          
    output 	logic	[7:0]			minute          ,          
    output 	logic	[7:0]			second          ,          
    output 	logic	[11:0]			device_temp     ,          
    output 	logic	[11:0]			device_vccint   ,          
    output 	logic	[11:0]			device_vccaux   ,          
    output 	logic	[11:0]			device_vccbram  ,          
    output 	logic					ecc_error                 
);

logic							clk_100m_rst	;
logic							dfifo_wren		;
logic			[7:0]			wr_cnt			;
logic			[23:0]			dfifo_wdata		;
logic							dfifo_rden		;
logic			[23:0]			dfifo_rdata		;
logic							dfifo_empty		;

logic 			[15:0]			year_t          ;          
logic 			[7:0]			month_t         ;          
logic 			[7:0]			day_t           ;          
logic 			[7:0]			hour_t          ;          
logic 			[7:0]			minute_t        ;          
logic 			[7:0]			second_t        ;          
logic 			[11:0]			device_temp_t   ;          
logic 			[11:0]			device_vccint_t ;          
logic 			[11:0]			device_vccaux_t ;          
logic 			[11:0]			device_vccbram_t;          
logic 							ecc_error_t     ;          

//125M到156.25M的pcie_user_rst异步复位
xpm_cdc_async_rst #(
   .DEST_SYNC_FF				(4							), 	// DECIMAL; range: 2-10
   .INIT_SYNC_FF				(0							), 	// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
   .RST_ACTIVE_HIGH				(0							)  	// DECIMAL; 0=active low reset, 1=active high reset
)xpm_cdc_async_rst_inst_pcie_rst(
   .dest_arst					(clk_100m_rst				), 	// 1-bit output: src_arst asynchronous reset signal synchronized to destination
																// clock domain. This output is registered. NOTE: Signal asserts asynchronously
																// but deasserts synchronously to dest_clk. Width of the reset signal is at least
																// (DEST_SYNC_FF*dest_clk) period.
   .dest_clk					(clk100mhz					),	// 1-bit input: Destination clock.
   .src_arst					(sys_rst					)	// 1-bit input: Source asynchronous reset signal.
);

always @(posedge clk100mhz or posedge clk_100m_rst)begin
    if(clk_100m_rst)begin
		dfifo_wren	<= 1'b0;
		wr_cnt		<= 8'b0;
		dfifo_wdata	<= 24'b0;
	end 
	else begin 
		dfifo_wren	<= 1'b1;

		if(wr_cnt >= 8'd11)
			wr_cnt	<= 8'd0;
		else 
			wr_cnt	<= wr_cnt + 8'd1;

		case(wr_cnt)
			8'd1   :begin dfifo_wdata <= {wr_cnt,year_t};end
			8'd2   :begin dfifo_wdata <= {wr_cnt,8'b0,month_t};end
			8'd3   :begin dfifo_wdata <= {wr_cnt,8'b0,day_t};end
			8'd4   :begin dfifo_wdata <= {wr_cnt,8'b0,hour_t};end
			8'd5   :begin dfifo_wdata <= {wr_cnt,8'b0,minute_t};end
			8'd6   :begin dfifo_wdata <= {wr_cnt,8'b0,second_t};end
			8'd7   :begin dfifo_wdata <= {wr_cnt,4'b0,device_temp_t};end
			8'd8   :begin dfifo_wdata <= {wr_cnt,4'b0,device_vccint_t};end
			8'd9   :begin dfifo_wdata <= {wr_cnt,4'b0,device_vccaux_t};end
			8'd10  :begin dfifo_wdata <= {wr_cnt,4'b0,device_vccbram_t};end
			8'd11  :begin dfifo_wdata <= {wr_cnt,15'b0,ecc_error_t};end
			default:begin dfifo_wdata <= 24'd0;end 
		endcase
	end 
end 

always @(posedge sys_clk or posedge sys_rst)begin
    if(sys_rst)begin
		year 		    <= 16'd0;      	
		month          	<= 8'd0;
		day            	<= 8'd0;
		hour           	<= 8'd0;
		minute         	<= 8'd0;
		second         	<= 8'd0;
		device_temp    	<= 12'd0;
		device_vccint  	<= 12'd0;
		device_vccaux  	<= 12'd0;
		device_vccbram	<= 12'd0;
		ecc_error		<= 1'd0;	
	end 
	else begin 
		case(dfifo_rdata[23:16])
			8'd1   :begin year			<= dfifo_rdata[15:0];end  		    
			8'd2   :begin month         <= dfifo_rdata[7:0];end  	
			8'd3   :begin day           <= dfifo_rdata[7:0];end  	
			8'd4   :begin hour          <= dfifo_rdata[7:0];end  	
			8'd5   :begin minute        <= dfifo_rdata[7:0];end  	
			8'd6   :begin second        <= dfifo_rdata[7:0];end  	
			8'd7   :begin device_temp   <= dfifo_rdata[11:0];end  	
			8'd8   :begin device_vccint <= dfifo_rdata[11:0];end  	
			8'd9   :begin device_vccaux <= dfifo_rdata[11:0];end  	
			8'd10  :begin device_vccbram<= dfifo_rdata[11:0];end 	
			8'd11  :begin ecc_error		<= dfifo_rdata[0];end 
		endcase 
	end 
end 

assign dfifo_rden = ~dfifo_empty;

afifo_ctrl_mod #(
    .WRITE_DATA_WIDTH           (24							),
    .READ_DATA_WIDTH            (24                         ),
    .FIFO_WRITE_DEPTH           (32                         ),
    .PROG_FULL_THRESH           (11                         )
)u_lb_pcie2mac_fifo_mod(
    .rst                        (clk_100m_rst               ),
    .wr_clk                     (clk100mhz                  ),
    .rd_clk                     (sys_clk                    ),
    .din                        (dfifo_wdata				),
    .wr_en                      (dfifo_wren				 	),
    .rd_en                      (dfifo_rden					),
    .dout                       (dfifo_rdata				),
    .full                       (							),
    .almost_full                (							),
    .empty                      (dfifo_empty	        	),
    .almost_empty               (							),
    .prog_full                  (				            ),
    .rd_data_count              (							),
    .wr_data_count              (							),
    .wr_rst_busy                (							),
    .rd_rst_busy                (							)
);

`ifndef SIM_MOD
monitor_7s u_monitor(
    .clk                        (clk100mhz                  ),
    .rst_n                      (~clk_100m_rst              ),
//output
    .year                       (year_t                     ),
    .month                      (month_t                    ),
    .day                        (day_t                      ),
    .hour                       (hour_t                     ),
    .minute                     (minute_t                   ),
    .second                     (second_t                   ),
    .device_temp                (device_temp_t              ),
    .device_vccint              (device_vccint_t            ),
    .device_vccaux              (device_vccaux_t            ),
    .device_vccbram             (device_vccbram_t           ),
    .ecc_error                  (ecc_error_t                ),
    .fpga_id                    (                           )
);
`else 
	assign year_t 			= 16'd2025;           
	assign month_t          = 8'd5; 
	assign day_t            = 8'd20; 
	assign hour_t           = 8'd11; 
	assign minute_t         = 8'd57; 
	assign second_t         = 8'd10; 
	assign device_temp_t    = 12'd400; 
	assign device_vccint_t  = 12'd500;  
	assign device_vccaux_t  = 12'd600;  
	assign device_vccbram_t = 12'd700;  
	assign ecc_error_t      = 1'b1; 
`endif


endmodule
