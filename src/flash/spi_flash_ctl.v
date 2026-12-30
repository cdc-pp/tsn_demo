`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2018/11/29 18:04:00
// Design Name: 
// Module Name: spi_flash_ctl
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

module spi_flash_ctl#(
	parameter 						ILA_ENA	= 0
)(
    input 			      			clk				,
	input 			      			pcie_clk		,
	input 			      			rst_n			,
    input 			      			spi_dpo			,	            
    input 			      			flash_ctl_vld	,
    input 			[31:0]			flash_ctl_datao	,
    output			      			spi_cs			,
    output			      			write_done		,
    output			      			read_done		,
    output			[7:0] 			read_data		,
    output            				spi_clk			,
    output  reg       				spi_dpi
);

reg   [7 : 0]    wait_cnt;
reg              spi_clk_en;             
reg   [3 : 0]    init_status;
reg   [7 : 0]    data_shift;
reg   [7 : 0]    send_data;
reg   [7:0]      read_data_o;                     
reg              flash_ctl_vld_r;
reg              flash_ctl_vld_r1;
reg              flash_ctl_vld_r2;
reg              read_done_r;
wire  [7:0]      write_data_lock;
wire             start_write_lock;
wire             start_read_lock;
reg              write_flash_done;
reg              read_flash_done;
reg  [31:0]      flash_ctl_datao_lock;
wire [31:0]      flash_datao;
wire             flash_wrfifo_empty;
wire             flash_rdfifo_empty;
wire [31:0]      flash_rdctl_datai;
reg  [31:0]      flash_rdctl_datao;
wire [31:0]      flash_rdctl_data_o;
reg              flash_rdctl_rd;
// reg              reset_n;
wire             reset_n;
reg              reset_r;
reg              flash_ctl_rd;
reg              flash_ctl_wr;
reg  [1:0]       flash_rd_status;

localparam    INIT_IDLE   = 4'd0;
localparam    COMMAND_SEL = 4'd1;
localparam    WRITE_BYTE  = 4'd2;
localparam    READ_BYTE   = 4'd3;
localparam    INIT_END    = 4'd4;

assign start_write_lock=flash_ctl_datao_lock[31];
assign start_read_lock =flash_ctl_datao_lock[29];
assign spi_cs          =flash_ctl_datao_lock[27];
assign write_data_lock =flash_ctl_datao_lock[7:0];
assign flash_rdctl_datai ={22'd0,write_flash_done,read_flash_done,read_data_o};
assign write_done = flash_rdctl_datao[9];
assign read_done  = flash_rdctl_datao[8];
assign read_data  = flash_rdctl_datao[7:0];
assign spi_clk = spi_clk_en ? ~clk : 1'b0;
/*
spi_ctl_fifo spi_wrfifo
  (	
	.rst      (!rst_n),
    .wr_clk   (pcie_clk),
    .rd_clk   (clk),
    .din      (flash_ctl_datao),
    .wr_en    (flash_ctl_vld),
    .rd_en    (flash_ctl_rd),
    .dout     (flash_datao),
    .full     (),
    .empty    (flash_wrfifo_empty)
  ); 

spi_ctl_fifo spi_rdfifo
  (	
	.rst      (!rst_n),
    .wr_clk   (clk),
    .rd_clk   (pcie_clk),
    .din      (flash_rdctl_datai),
    .wr_en    (flash_ctl_wr),
    .rd_en    (flash_rdctl_rd),
    .dout     (flash_rdctl_data_o),
    .full     (),
    .empty    (flash_rdfifo_empty)
  );    
*/
afifo_ctrl_mod #(
	.WRITE_DATA_WIDTH           (32                           	),
	.READ_DATA_WIDTH            (32                           	),
	.FIFO_WRITE_DEPTH           (256                            ),
	.PROG_FULL_THRESH           (250                            )
)u_spi_wrfifo(
	.rst                        (!rst_n                        	),
	.wr_clk	                    (pcie_clk						),
	.rd_clk	                    (clk	                       	),
	.din                        (flash_ctl_datao				),
	.wr_en                      (flash_ctl_vld					),
	.rd_en                      (flash_ctl_rd			    	),
	.dout                       (flash_datao					),
	.full                       (								),
	.almost_full                (								),
	.empty                      (flash_wrfifo_empty			    ),
	.almost_empty               (								),
	.prog_full                  (					            ),
	.rd_data_count              (								),
	.wr_data_count              (								),
	.wr_rst_busy                (								),
	.rd_rst_busy                (								)
);

afifo_ctrl_mod #(
	.WRITE_DATA_WIDTH           (32                           	),
	.READ_DATA_WIDTH            (32                           	),
	.FIFO_WRITE_DEPTH           (256                            ),
	.PROG_FULL_THRESH           (250                            )
)u_spi_rdfifo(
	.rst                        (!reset_n                       ),
	.wr_clk	                    (clk							),
	.rd_clk	                    (pcie_clk	                    ),
	.din                        (flash_rdctl_datai				),
	.wr_en                      (flash_ctl_wr					),
	.rd_en                      (flash_rdctl_rd			    	),
	.dout                       (flash_rdctl_data_o				),
	.full                       (								),
	.almost_full                (								),
	.empty                      (flash_rdfifo_empty			    ),
	.almost_empty               (								),
	.prog_full                  (					            ),
	.rd_data_count              (								),
	.wr_data_count              (								),
	.wr_rst_busy                (								),
	.rd_rst_busy                (								)
);
/*
always @(posedge clk or negedge rst_n) 
begin
     if(!rst_n) begin
	   reset_n <= 1'b0;
	   reset_r <= 1'b0;
	 end
	 else begin
	   {reset_n,reset_r} <= {reset_r,1'b1};
	 end
end
*/
//125M到10M的sys_rst异步复位
xpm_cdc_async_rst #(
   .DEST_SYNC_FF				(4							), 	// DECIMAL; range: 2-10
   .INIT_SYNC_FF				(0							), 	// DECIMAL; 0=disable simulation init values, 1=enable simulation init values
   .RST_ACTIVE_HIGH				(0							)  	// DECIMAL; 0=active low reset, 1=active high reset
)xpm_cdc_async_rst_inst_pcie_rst(
   .dest_arst					(reset_n					), 	// 1-bit output: src_arst asynchronous reset signal synchronized to destination
																// clock domain. This output is registered. NOTE: Signal asserts asynchronously
																// but deasserts synchronously to dest_clk. Width of the reset signal is at least
																// (DEST_SYNC_FF*dest_clk) period.
   .dest_clk					(clk						),	// 1-bit input: Destination clock.
   .src_arst					(rst_n						)	// 1-bit input: Source asynchronous reset signal.
);

always @(posedge pcie_clk or negedge rst_n) 
begin
    if(!rst_n) begin
        flash_rdctl_rd    <= 1'b0;
		flash_rd_status   <= 2'd0;
		flash_rdctl_datao <= 32'd0;
	end
	else begin
	    case(flash_rd_status)
		    2'd0 : begin			
	            if(flash_rdfifo_empty==1'b0) begin
		           flash_rdctl_rd    <= 1'b1;
				   flash_rdctl_datao <= flash_rdctl_data_o;
				   flash_rd_status   <= 2'd1;
		        end
		        else begin
				   if(flash_ctl_vld==1'b1) begin
				      flash_rdctl_datao <= 32'd0;
				   end
				   else begin
				      flash_rdctl_datao <= flash_rdctl_datao;
				   end
		           flash_rdctl_rd    <= 1'b0 ;
				   flash_rd_status   <= 2'd0 ;
		        end
			end
			2'd1 : begin
			       flash_rdctl_rd <= 1'b0;
				   flash_rd_status<= 2'd0;
			end
			2'd2 : begin
			       flash_rdctl_rd <= 1'b0;
				   flash_rd_status<= 2'd0;
			end
			default : begin
			       flash_rdctl_rd <= 1'b0;
				   flash_rd_status<= 2'd0;
			end
		endcase
	end
end
	   
always @(posedge clk or negedge reset_n) 
begin
    if(!reset_n) begin
	    wait_cnt <= 8'h0;
		flash_ctl_datao_lock <= 32'h08000000;
		send_data            <= 8'h0;
		write_flash_done     <= 1'b0;
		read_flash_done      <= 1'b0;
		flash_ctl_rd         <= 1'b0;
		flash_ctl_wr         <= 1'b0;
		spi_clk_en           <= 1'b0;
		spi_dpi              <= 1'b0;
		data_shift           <= 8'd0;
		read_data_o          <= 8'd0;
		init_status          <= INIT_IDLE;
	end
    else begin
	    case(init_status)
		    INIT_IDLE : begin
			    if(flash_wrfifo_empty==1'b0) begin				    
				    init_status          <= COMMAND_SEL;
					flash_ctl_datao_lock <= flash_datao;
				end
				else begin
				    wait_cnt             <= 8'd0;
					init_status          <= INIT_IDLE;
				end
				flash_ctl_wr         <= 1'b0;
			end
			COMMAND_SEL : begin
			    if(start_write_lock==1'b1 && spi_cs==1'b0) begin
			        wait_cnt          <= 8'd0;
					flash_ctl_rd      <= 1'b1;
					flash_ctl_wr      <= 1'b1;
			        write_flash_done  <= 1'b0;
				    read_flash_done   <= 1'b0;
				    spi_clk_en        <= 1'b0;
				    spi_dpi           <= 1'b0;
			        send_data         <= write_data_lock;
				    init_status       <= WRITE_BYTE;
                end
			    else if(start_read_lock==1'b1 && spi_cs==1'b0) begin
			        wait_cnt          <= 8'd0;
					flash_ctl_rd      <= 1'b1;
					flash_ctl_wr      <= 1'b1;
			        read_flash_done   <= 1'b0;
				    write_flash_done  <= 1'b0;
				    spi_dpi           <= 1'b0;
				    spi_clk_en        <= 1'b1;
			        init_status       <= READ_BYTE;
			    end
				else begin
				    flash_ctl_rd      <= 1'b1;
					flash_ctl_wr      <= 1'b0;
			        wait_cnt          <= 8'd0;
				    spi_clk_en        <= 1'b0;
				    spi_dpi           <= 1'b0;
				    write_flash_done  <= write_flash_done;
				    read_flash_done   <= read_flash_done;
			        init_status       <= INIT_END;
				end
			end
            WRITE_BYTE : begin
			    flash_ctl_rd      <= 1'b0;				
                if(wait_cnt>=8'd8) begin
                    spi_clk_en  <= 1'b0;
                    wait_cnt <= 8'd0;
                    spi_dpi<= send_data[8'd7-wait_cnt];
					flash_ctl_wr     <= 1'b1;
                    write_flash_done <= 1'b1;
                    init_status <= INIT_END;
                end
                else begin
				    flash_ctl_wr <= 1'b0;
                    spi_clk_en   <= 1'b1;
                    spi_dpi<= send_data[8'd7-wait_cnt];
                    wait_cnt    <= wait_cnt + 8'd1;
                    init_status <= WRITE_BYTE;
                end
			end
			READ_BYTE : begin
			    flash_ctl_rd      <= 1'b0;				
				if(wait_cnt>=8'd8) begin
					spi_clk_en<= 1'b0;
					wait_cnt  <= 8'd0;
					flash_ctl_wr <= 1'b1;
					read_flash_done <= 1'b1;
					read_data_o <= data_shift;					
					init_status <= INIT_END;
				end
			    else if(wait_cnt==8'd7) begin
					spi_clk_en  <= 1'b0;
					data_shift[8'd7-wait_cnt] <= spi_dpo;
		            wait_cnt    <= wait_cnt + 8'd1;
		            init_status <= READ_BYTE;
			    end
				else begin
				    flash_ctl_wr <= 1'b0;
					spi_clk_en   <= 1'b1;
					data_shift[8'd7-wait_cnt] <= spi_dpo;
					wait_cnt    <= wait_cnt + 8'd1;
					init_status <= READ_BYTE;
				end
			end			
	        INIT_END : begin
			        flash_ctl_rd <= 1'b0;
		            flash_ctl_wr <= 1'b0;
					spi_clk_en<= 1'b0;
					wait_cnt  <= 8'd0;
					data_shift<=8'd0;
                    if(spi_cs==1'b1) begin
                       flash_ctl_wr<= 1'b1;					
					   read_data_o<=8'd0;
					   write_flash_done <= 1'b0;
					   read_flash_done  <= 1'b0;
					end
					else begin
					   read_data_o<=read_data_o;
					   write_flash_done <= write_flash_done;
					   read_flash_done  <= read_flash_done;
					end
					init_status <= INIT_IDLE;
			end
			default : begin
			        flash_ctl_rd <= 1'b0;
		            flash_ctl_wr <= 1'b0;
					wait_cnt <= 8'd0;
					spi_clk_en<= 1'b0;
					init_status <= INIT_IDLE ;
			end
		endcase
	end
end
	
`ifndef SIM_MOD
	generate
		if(ILA_ENA)begin
			ila_spi_flash_ctrl ila_ila_spi_flash_ctrl(
				.clk	(pcie_clk	), // input wire clk				
				.probe0	({flash_wrfifo_empty,init_status,flash_ctl_datao_lock,start_write_lock,wait_cnt,write_flash_done,read_flash_done,spi_clk_en,flash_ctl_wr,flash_ctl_rd,
						   flash_rdfifo_empty,read_data_o,flash_ctl_datao,spi_clk,start_read_lock,spi_cs,write_data_lock,flash_rdctl_rd,write_done,read_data,read_done,
						   flash_rd_status,flash_rdctl_datao,flash_ctl_vld}
									) // input wire [255:0] probe0
			 );
		end
	endgenerate
`endif		 
endmodule			
			
						
         			
         