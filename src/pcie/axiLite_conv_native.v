`timescale 1ns / 100ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 		UESTCOC
// Engineer: 		Deam
// 
// Create Date:     2022�??8�??12�??  9:33:36  
// Design Name:     
// Module Name:      
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module axiLite_conv_native #(
	parameter					ADDR_WAITH	= 32,
	parameter					DATA_WAITH	= 32,
	parameter					RD_DLY		= 5 ,
    parameter                   RD_MODL     = 1  //当为1时，m_r_data_valid 才有�??
)(			
	input						sys_clk 		 ,
	input						reset_n          ,
													
	input	[ADDR_WAITH-1:0]	s_axi_araddr 	 ,
	output						s_axi_arready    ,
	input						s_axi_arvalid    ,
  
	input	[ADDR_WAITH-1:0]	s_axi_awaddr 	 ,
	output						s_axi_awready    ,
	input						s_axi_awvalid    ,
												
	output	[DATA_WAITH-1:0]	s_axi_rdata 	 ,
	input						s_axi_rready     ,
	output						s_axi_rvalid     ,
	output	[1:0]				s_axi_rresp      ,
													
	input	[DATA_WAITH-1:0]	s_axi_wdata 	 ,
	output						s_axi_wready     ,
	input						s_axi_wvalid     ,
	input	[DATA_WAITH/8-1:0]	s_axi_wstrb 	 ,
													
	output	[1:0]				s_axi_bresp 	 ,
	input						s_axi_bready     ,
	output						s_axi_bvalid     ,
													
	output	reg					m_w_en           ,
	output	reg[ADDR_WAITH-1:0]	m_w_addr         ,
	output	reg[DATA_WAITH-1:0]	m_w_data         ,
													
	output						m_r_en           ,
	output	   [ADDR_WAITH-1:0]	m_r_addr         ,
	input	   [DATA_WAITH-1:0]	m_r_data         ,
    input                       m_r_data_valid
);

// AXI4LITE signals
reg [ADDR_WAITH-1 : 0] 	axi_awaddr;
reg  					axi_awready;
reg  					axi_wready;
reg [1 : 0] 			axi_bresp;
reg  					axi_bvalid;
reg [ADDR_WAITH-1 : 0] 	axi_araddr;
reg  					axi_arready;
reg [DATA_WAITH-1 : 0] 	axi_rdata;
reg [1 : 0] 			axi_rresp;
reg  					axi_rvalid;

// Example-specific design signals
// local parameter for addressing 32 bit / 64 bit C_S_AXI_DATA_WIDTH
// ADDR_LSB is used for addressing 32/64 bit registers/memories
// ADDR_LSB = 2 for 32 bits (n downto 2)
// ADDR_LSB = 3 for 64 bits (n downto 3)
localparam integer ADDR_LSB = (DATA_WAITH/32) + 1;
localparam integer OPT_MEM_ADDR_BITS = 1;
	
wire 					S_AXI_ACLK	  = sys_clk;
wire 					S_AXI_ARESETN = reset_n;
wire 					S_AXI_AWVALID = s_axi_awvalid;
wire 					S_AXI_WVALID  = s_axi_wvalid;
wire					S_AXI_BREADY  = s_axi_bready;
wire	[ADDR_WAITH-1:0]S_AXI_AWADDR  = s_axi_awaddr;
wire	[ADDR_WAITH-1:0]S_AXI_ARADDR  = s_axi_araddr;
wire					S_AXI_ARVALID = s_axi_arvalid;
wire 					S_AXI_RREADY  = s_axi_rready;


assign s_axi_awready		= axi_awready;
assign s_axi_wready			= axi_wready;
assign s_axi_bresp			= axi_bresp;
assign s_axi_bvalid			= axi_bvalid;
assign s_axi_arready		= axi_arready;
assign s_axi_rdata			= axi_rdata;
assign s_axi_rresp			= axi_rresp;
assign s_axi_rvalid			= axi_rvalid;
assign m_r_addr   		    = axi_araddr;

/****************************************************/
wire			  m_r_en_ack;
reg [RD_DLY-1:0]  m_r_en_ack_f;
reg               st;
reg [7:0]         time_cnt;
localparam TIMEOUT = 125;//8ns单位对应1us
generate 
    if(RD_MODL == 1) begin 
        always @( posedge S_AXI_ACLK )	begin
            if ( S_AXI_ARESETN == 1'b0 ) begin 
                time_cnt                <= 'd0;
                st                      <= 'd0;
            end else begin 
                case(st)
                    'd0: begin 
                        st              <= m_r_en ? 'd1 : 'd0;
                        time_cnt        <= 'd0;
                    end 
                    'd1: begin 
                        if(m_r_data_valid) begin 
                            st          <= 'd0;
                        end else if(time_cnt == TIMEOUT-1) begin 
                            st          <= 'd0;
                        end else begin 
                            st          <= 'd1;
                        end 
                        time_cnt        <= time_cnt == TIMEOUT-1 ? 'd0 : time_cnt + 1;
                    end 
                    default:time_cnt    <= 'd0;
                endcase 
            end
        end

        assign m_r_en_ack = (st=='d1 && m_r_data_valid) || (st=='d1 && time_cnt == TIMEOUT-1);

    end else begin 

        always @( posedge S_AXI_ACLK )	begin
            if ( S_AXI_ARESETN == 1'b0 ) 
                m_r_en_ack_f    <= 0;
            else if(m_r_en)
                m_r_en_ack_f[0] <= 1;
            else 
                m_r_en_ack_f	<= {m_r_en_ack_f,1'b0};
        end

        assign m_r_en_ack = m_r_en_ack_f[RD_DLY-1];
        
    end 
endgenerate
`ifndef SIM_MOD
/****************************************************/
// Implement axi_awready generation
// axi_awready is asserted for one S_AXI_ACLK clock cycle when both
// S_AXI_AWVALID and S_AXI_WVALID are asserted. axi_awready is
// de-asserted when reset is low.
reg	 					aw_en;

always @( posedge S_AXI_ACLK )	begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_awready <= 1'b0;
		aw_en <= 1'b1;
	end 
	else begin    
		if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en) begin
			// slave is ready to accept write address when 
			// there is a valid write address and write data
			// on the write address and data bus. This design 
			// expects no outstanding transactions. 
			axi_awready <= 1'b1;
			aw_en <= 1'b0;
		end
		else if (S_AXI_BREADY && axi_bvalid) begin
			aw_en <= 1'b1;
			axi_awready <= 1'b0;
		end
		else 
			axi_awready <= 1'b0;
	end 
end       

// Implement axi_awaddr latching
// This process is used to latch the address when both 
// S_AXI_AWVALID and S_AXI_WVALID are valid. 
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_awaddr <= 0;
	end 
	else begin    
		if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en) begin
			// Write Address latching 
			axi_awaddr <= S_AXI_AWADDR;
		end
	end 
end       

// Implement axi_wready generation
// axi_wready is asserted for one S_AXI_ACLK clock cycle when both
// S_AXI_AWVALID and S_AXI_WVALID are asserted. axi_wready is 
// de-asserted when reset is low. 
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 	begin
	  axi_wready <= 1'b0;
	end 
	else begin    
		if (~axi_wready && S_AXI_WVALID && S_AXI_AWVALID && aw_en ) begin
			// slave is ready to accept write data when 
			// there is a valid write address and write data
			// on the write address and data bus. This design 
			// expects no outstanding transactions. 
			axi_wready <= 1'b1;
		end
		else begin
			axi_wready <= 1'b0;
	    end
	end 
end       

// Implement memory mapped register select and write logic generation
// The write data is accepted and written to memory mapped registers when
// axi_awready, S_AXI_WVALID, axi_wready and S_AXI_WVALID are asserted. Write strobes are used to
// select byte enables of slave registers while writing.
// These registers are cleared when reset (active low) is applied.
// Slave register write enable is asserted when valid address and data are available
// and the slave is ready to accept the write address and write data.
integer byte_index;

always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		m_w_en		<= 0;
		m_w_addr 	<= 0;
		m_w_data 	<= 0;
	end 
	else if (axi_wready && S_AXI_WVALID && axi_awready && S_AXI_AWVALID) begin
		m_w_en							<= 1;
		m_w_addr[ADDR_WAITH-1:ADDR_LSB]	<= axi_awaddr[ADDR_WAITH-1:ADDR_LSB];
		m_w_addr[ADDR_LSB-1:0] 			<= 0;
		for ( byte_index = 0; byte_index <= (DATA_WAITH/8)-1; byte_index = byte_index+1 )
			if ( s_axi_wstrb[byte_index] == 1 ) 
				m_w_data[(byte_index*8) +: 8] <= s_axi_wdata[(byte_index*8) +: 8]; 
	end
	else 	
		m_w_en <= 0;
end   


/****************************************************/
/****************************************************/
// Implement write response logic generation
// The write response and response valid signals are asserted by the slave 
// when axi_wready, S_AXI_WVALID, axi_wready and S_AXI_WVALID are asserted.  
// This marks the acceptance of address and indicates the status of 
// write transaction.
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_bvalid  <= 0;
		axi_bresp   <= 2'b0;
	end 
	else begin    
		if (axi_awready && S_AXI_AWVALID && ~axi_bvalid && axi_wready && S_AXI_WVALID) begin
				// indicates a valid write response is available
				axi_bvalid <= 1'b1;
				axi_bresp  <= 2'b0; // 'OKAY' response 
		end                         // work error responses in future
		else begin
			if (S_AXI_BREADY && axi_bvalid) begin
				//check if bready is asserted while bvalid is high) 
				//(there is a possibility that bready is always asserted high)   
				axi_bvalid <= 1'b0; 
			end  
		end
	end
end   


// Implement axi_arready generation
// axi_arready is asserted for one S_AXI_ACLK clock cycle when
// S_AXI_ARVALID is asserted. axi_awready is 
// de-asserted when reset (active low) is asserted. 
// The read address is also latched when S_AXI_ARVALID is 
// asserted. axi_araddr is reset to zero on reset assertion.

reg  axi_arreay_flag;

always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 	begin
		axi_arready 	<= 1'b0;
		axi_araddr  	<= 32'b0;
		axi_arreay_flag	<= 0;
	end 
	else begin    
		if(axi_arreay_flag & S_AXI_ARVALID) begin
			axi_arready 	<= 1;
			axi_arreay_flag <= 0;
		end
		else if (~axi_arready && S_AXI_ARVALID) begin
			// indicates that the slave has acceped the valid read address
			axi_arreay_flag <= 1;
			// Read address latching
			axi_araddr[ADDR_WAITH-1:ADDR_LSB]  	<= S_AXI_ARADDR[ADDR_WAITH-1:ADDR_LSB];
			axi_araddr[ADDR_LSB-1:0]			<= 0;
		end
		else begin
			axi_arreay_flag <= 1'b0;
			axi_arready   	<= 0;
		end
	end
end       

// Implement axi_arvalid generation
// axi_rvalid is asserted for one S_AXI_ACLK clock cycle when both 
// S_AXI_ARVALID and axi_arready are asserted. The slave registers 
// data are available on the axi_rdata bus at this instance. The 
// assertion of axi_rvalid marks the validity of read data on the 
// bus and axi_rresp indicates the status of read transaction.axi_rvalid 
// is deasserted on reset (active low). axi_rresp and axi_rdata are 
// cleared to zero on reset (active low).  
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_rvalid <= 0;
		axi_rresp  <= 0;
	end 
	else begin    
		// if (axi_arready && S_AXI_ARVALID && ~axi_rvalid && m_r_en_ack) begin
		if ( ~axi_rvalid && m_r_en_ack) begin
			// Valid read data is available at the read data bus
			axi_rvalid <= 1'b1;
			axi_rresp  <= 2'b0; // 'OKAY' response
		end   
		else if (axi_rvalid && S_AXI_RREADY)		
			// Read data is accepted by the master
			axi_rvalid <= 1'b0;
	end
end    


// Implement memory mapped register select and read logic generation
// Slave register read enable is asserted when valid address is available
// and the slave is ready to accept the read address.
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 
		axi_rdata  <= 0;
	// else if (axi_arready & S_AXI_ARVALID & ~axi_rvalid & m_r_en_ack)
	else if (m_r_en_ack)
		axi_rdata <= m_r_data;     // register read data
end    
	
assign m_r_en = axi_arreay_flag && S_AXI_ARVALID && ~axi_rvalid;

/****************************************************/

`else 

/****************************************************/
// Implement axi_awready generation
// axi_awready is asserted for one S_AXI_ACLK clock cycle when both
// S_AXI_AWVALID and S_AXI_WVALID are asserted. axi_awready is
// de-asserted when reset is low.
reg	 					aw_en;

always @( posedge S_AXI_ACLK )	begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_awready <= 1'b0;
		aw_en <= 1'b1;
	end 
	else begin    
		if (~axi_awready && S_AXI_AWVALID && aw_en) begin
			// slave is ready to accept write address when 
			// there is a valid write address and write data
			// on the write address and data bus. This design 
			// expects no outstanding transactions. 
			axi_awready <= 1'b1;
			aw_en <= 1'b0;
		end
		else if (S_AXI_BREADY && axi_bvalid) begin
			aw_en <= 1'b1;
			axi_awready <= 1'b0;
		end
		else 
			axi_awready <= 1'b0;
	end 
end       

// Implement axi_awaddr latching
// This process is used to latch the address when both 
// S_AXI_AWVALID and S_AXI_WVALID are valid. 
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_awaddr <= 0;
	end 
	else begin    
		if (~axi_awready && S_AXI_AWVALID && aw_en) begin
			// Write Address latching 
			axi_awaddr <= S_AXI_AWADDR;
		end
	end 
end       

// Implement axi_wready generation
// axi_wready is asserted for one S_AXI_ACLK clock cycle when both
// S_AXI_AWVALID and S_AXI_WVALID are asserted. axi_wready is 
// de-asserted when reset is low. 
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 	begin
	  axi_wready <= 1'b0;
	end 
	else begin    
		if (~axi_wready && S_AXI_WVALID ) begin
			// slave is ready to accept write data when 
			// there is a valid write address and write data
			// on the write address and data bus. This design 
			// expects no outstanding transactions. 
			axi_wready <= 1'b1;
		end
		else begin
			axi_wready <= 1'b0;
	    end
	end 
end       

// Implement memory mapped register select and write logic generation
// The write data is accepted and written to memory mapped registers when
// axi_awready, S_AXI_WVALID, axi_wready and S_AXI_WVALID are asserted. Write strobes are used to
// select byte enables of slave registers while writing.
// These registers are cleared when reset (active low) is applied.
// Slave register write enable is asserted when valid address and data are available
// and the slave is ready to accept the write address and write data.
integer byte_index;

always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		m_w_en		<= 0;
		m_w_addr 	<= 0;
		m_w_data 	<= 0;
	end 
	else if (axi_wready && S_AXI_WVALID) begin
		m_w_en							<= 1;
		m_w_addr[ADDR_WAITH-1:ADDR_LSB]	<= axi_awaddr[ADDR_WAITH-1:ADDR_LSB];
		m_w_addr[ADDR_LSB-1:0] 			<= 0;
		for ( byte_index = 0; byte_index <= (DATA_WAITH/8)-1; byte_index = byte_index+1 )
			if ( s_axi_wstrb[byte_index] == 1 ) 
				m_w_data[(byte_index*8) +: 8] <= s_axi_wdata[(byte_index*8) +: 8]; 
	end
	else 	
		m_w_en <= 0;
end   


/****************************************************/
/****************************************************/
// Implement write response logic generation
// The write response and response valid signals are asserted by the slave 
// when axi_wready, S_AXI_WVALID, axi_wready and S_AXI_WVALID are asserted.  
// This marks the acceptance of address and indicates the status of 
// write transaction.
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_bvalid  <= 0;
		axi_bresp   <= 2'b0;
	end 
	else begin    
		if (~axi_bvalid && axi_wready) begin
				// indicates a valid write response is available
				axi_bvalid <= 1'b1;
				axi_bresp  <= 2'b0; // 'OKAY' response 
		end                         // work error responses in future
		else begin
			if (S_AXI_BREADY && axi_bvalid) begin
				//check if bready is asserted while bvalid is high) 
				//(there is a possibility that bready is always asserted high)   
				axi_bvalid <= 1'b0; 
			end  
		end
	end
end   

// Implement axi_arready generation
// axi_arready is asserted for one S_AXI_ACLK clock cycle when
// S_AXI_ARVALID is asserted. axi_awready is 
// de-asserted when reset (active low) is asserted. 
// The read address is also latched when S_AXI_ARVALID is 
// asserted. axi_araddr is reset to zero on reset assertion.

reg  axi_arreay_flag;

always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 	begin
		axi_arready 	<= 1'b0;
		axi_araddr  	<= 32'b0;
		axi_arreay_flag	<= 0;
	end 
	else begin    
		if(axi_arreay_flag & S_AXI_ARVALID) begin
			axi_arready 	<= 1;
			axi_arreay_flag <= 0;
		end
		else if (~axi_arready && S_AXI_ARVALID) begin
			// indicates that the slave has acceped the valid read address
			axi_arreay_flag <= 1;
			// Read address latching
			axi_araddr[ADDR_WAITH-1:ADDR_LSB]  	<= S_AXI_ARADDR[ADDR_WAITH-1:ADDR_LSB];
			axi_araddr[ADDR_LSB-1:0]			<= 0;
		end
		else begin
			axi_arreay_flag <= 1'b0;
			axi_arready   	<= 0;
		end
	end
end       

// Implement axi_arvalid generation
// axi_rvalid is asserted for one S_AXI_ACLK clock cycle when both 
// S_AXI_ARVALID and axi_arready are asserted. The slave registers 
// data are available on the axi_rdata bus at this instance. The 
// assertion of axi_rvalid marks the validity of read data on the 
// bus and axi_rresp indicates the status of read transaction.axi_rvalid 
// is deasserted on reset (active low). axi_rresp and axi_rdata are 
// cleared to zero on reset (active low).  
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) begin
		axi_rvalid <= 0;
		axi_rresp  <= 0;
	end 
	else begin    
		// if (axi_arready && S_AXI_ARVALID && ~axi_rvalid && m_r_en_ack) begin
		if ( ~axi_rvalid && m_r_en_ack) begin
			// Valid read data is available at the read data bus
			axi_rvalid <= 1'b1;
			axi_rresp  <= 2'b0; // 'OKAY' response
		end   
		else if (axi_rvalid && S_AXI_RREADY)		
			// Read data is accepted by the master
			axi_rvalid <= 1'b0;
	end
end    


// Implement memory mapped register select and read logic generation
// Slave register read enable is asserted when valid address is available
// and the slave is ready to accept the read address.
always @( posedge S_AXI_ACLK ) begin
	if ( S_AXI_ARESETN == 1'b0 ) 
		axi_rdata  <= 0;
	// else if (axi_arready & S_AXI_ARVALID & ~axi_rvalid & m_r_en_ack)
	else if (m_r_en_ack)
		axi_rdata <= m_r_data;     // register read data
end    
	
assign m_r_en = axi_arreay_flag && S_AXI_ARVALID && ~axi_rvalid;

/****************************************************/

`endif


endmodule
