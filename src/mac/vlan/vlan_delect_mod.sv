`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2025/03/21 14:51:19
// Design Name: 
// Module Name: vlan_delect_mod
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


module vlan_delect_mod#(
	parameter						DW		= 128		,
	parameter						UW		= 1         ,
	parameter						ILA_ENA = 0
)(
	input							sys_clk				,
	input							sys_rst				,	
	input							cnt_rst				,
	
	output 	logic	[7:0][63:0] 	vlande_pritx_count	,

	mac_user_intf.sink				s_axis_intf			,
	mac_user_intf.source			m_axis_intf	
);

localparam KW = DW/8;

typedef	enum bit[1:0]	{ST_IDLE, ST_VLAN ,ST_OS} STATE;
STATE							st					;
mac_user_intf#(.DW(DW),.UW(UW))	devlan_axis_intf()	;

logic			[1:0]			step				;
logic			[DW-32-1:0]		data_buf			;
logic			[KW-4-1:0]		keep_buf			;
logic			[2:0]			pri					;

assign s_axis_intf.tready 		= ((st == ST_VLAN && step < 2'd1) || st == ST_OS || st == ST_IDLE) && devlan_axis_intf.tready;
assign devlan_axis_intf.tready	= m_axis_intf.tready;
assign m_axis_intf.tvalid		= devlan_axis_intf.tvalid;	
assign m_axis_intf.tdata		= devlan_axis_intf.tdata;	
assign m_axis_intf.tkeep		= devlan_axis_intf.tkeep;	
assign m_axis_intf.tuser		= devlan_axis_intf.tuser;	
assign m_axis_intf.tlast		= devlan_axis_intf.tlast;

always @(posedge sys_clk or posedge sys_rst) begin
	if(sys_rst)begin
		pri						<= 3'b0;
		data_buf				<= {(DW-32){1'b0}};	
		keep_buf				<= {(KW-4){1'b0}};	
		step					<= 2'd0;	
		devlan_axis_intf.tvalid	<= 1'b0;
		devlan_axis_intf.tdata	<= {DW{1'b0}};
		devlan_axis_intf.tkeep	<= {KW{1'b0}};
		devlan_axis_intf.tuser	<= {UW{1'b0}};
		devlan_axis_intf.tlast	<= 1'b0;	
		st						<= ST_IDLE;
	end 
	else begin 
		case(st)
			ST_IDLE:begin 
				devlan_axis_intf.tvalid		<= 1'b0;
				step 						<= 2'd0;
				pri							<= 3'b0;
				
				if(s_axis_intf.tvalid & s_axis_intf.tready && s_axis_intf.tdata[DW-96-1:DW-112] == 16'h8100) begin 
					pri						<= s_axis_intf.tdata[DW-96-16-1:DW-96-16-3];
					if(DW == 256) begin 
						data_buf				<= {s_axis_intf.tdata[255:160],s_axis_intf.tdata[127:0]};
						keep_buf				<= {s_axis_intf.tkeep[31:20],s_axis_intf.tkeep[15:0]};
						devlan_axis_intf.tdata	<= {s_axis_intf.tdata[255:160],s_axis_intf.tdata[127:0],32'd0};
						devlan_axis_intf.tkeep	<= {s_axis_intf.tkeep[31:20],s_axis_intf.tkeep[15:0],4'b0};
					end 
					else begin 
						data_buf				<= s_axis_intf.tdata[127:32];
						keep_buf				<= s_axis_intf.tkeep[15:4];
						devlan_axis_intf.tdata	<= {s_axis_intf.tdata[127:32],32'd0};
						devlan_axis_intf.tkeep	<= {s_axis_intf.tkeep[15:4],4'b0};
					end 
					devlan_axis_intf.tvalid	<= s_axis_intf.tlast;
					devlan_axis_intf.tlast	<= s_axis_intf.tlast;
					devlan_axis_intf.tuser	<= s_axis_intf.tuser;
					st						<= s_axis_intf.tlast ? ST_IDLE : ST_VLAN; 	
				end 
				else if(s_axis_intf.tvalid & s_axis_intf.tready) begin
					pri						<= 3'd0;
					devlan_axis_intf.tvalid	<= s_axis_intf.tvalid;
					devlan_axis_intf.tdata	<= s_axis_intf.tdata;
					devlan_axis_intf.tkeep	<= s_axis_intf.tkeep;
					devlan_axis_intf.tuser	<= s_axis_intf.tuser;
					devlan_axis_intf.tlast	<= s_axis_intf.tlast;
					st						<= s_axis_intf.tlast ? ST_IDLE : ST_OS; 
				end 
				else  
					st						<= ST_IDLE;
			end 
			ST_VLAN:begin 
				case(step) 
					2'd0:begin //去掉vlan_tag
						devlan_axis_intf.tkeep		<= {keep_buf,s_axis_intf.tkeep[KW-1:KW-4]};
						devlan_axis_intf.tdata		<= {data_buf,s_axis_intf.tdata[DW-1:DW-32]};
						devlan_axis_intf.tuser		<= s_axis_intf.tuser;

						if(s_axis_intf.tvalid & s_axis_intf.tready)begin
							data_buf				<= s_axis_intf.tdata[DW-32-1:0];
							keep_buf				<= s_axis_intf.tkeep[KW-4-1:0];
							devlan_axis_intf.tvalid	<= 1'b1;
							devlan_axis_intf.tlast 	<= (s_axis_intf.tkeep[KW-4-1:0] == 12'd0) && s_axis_intf.tlast;
							if(s_axis_intf.tlast)begin
								st 					<= (s_axis_intf.tkeep[KW-4-1:0] == 0)? ST_IDLE : ST_VLAN;
								step 				<= (s_axis_intf.tkeep[KW-4-1:0] == 0)? 2'd0 : 2'd1;
							end
							else begin
								step 				<= 2'd0;
								st 					<= ST_VLAN;
							end
						end
						else begin
							devlan_axis_intf.tvalid	<= 1'b0;
							devlan_axis_intf.tlast 	<= 1'b0;
							step 					<= 2'd0;							
							st 						<= ST_VLAN;
						end 						
					end 
					2'd1:begin 
						devlan_axis_intf.tkeep	<= {keep_buf[KW-4-1:0],4'b0};;
						devlan_axis_intf.tdata	<= {data_buf[DW-32-1:0],32'b0};
						devlan_axis_intf.tvalid	<= (|keep_buf[KW-4-1:0]);
						devlan_axis_intf.tuser	<= devlan_axis_intf.tuser;						
						devlan_axis_intf.tlast	<= (|keep_buf[KW-4-1:0]);
						step					<= 2'd0;
						st						<= ST_IDLE;
					end 
				endcase
			end
			ST_OS : begin 
				st								<= (s_axis_intf.tvalid & s_axis_intf.tready & s_axis_intf.tlast) ? ST_IDLE : ST_OS ;
				devlan_axis_intf.tkeep			<= s_axis_intf.tkeep;
				devlan_axis_intf.tdata			<= s_axis_intf.tdata;
				devlan_axis_intf.tlast			<= s_axis_intf.tlast;
				devlan_axis_intf.tuser			<= s_axis_intf.tuser;
				devlan_axis_intf.tvalid			<= s_axis_intf.tvalid & s_axis_intf.tready ;
			end
			default : begin
				pri						<= 3'b0;
				data_buf				<= {(DW-32){1'b0}};	
				keep_buf				<= {(KW-4){1'b0}};	
				step					<= 2'd0;	
				devlan_axis_intf.tvalid	<= 1'b0;
				devlan_axis_intf.tdata	<= {DW{1'b0}};
				devlan_axis_intf.tkeep	<= {KW{1'b0}};
				devlan_axis_intf.tuser	<= {UW{1'b0}};
				devlan_axis_intf.tlast	<= 1'b0;		
				st						<= ST_IDLE;			
			end
		endcase
	end 
end 

generate
for(genvar ii=0;ii<8;ii=ii+1)begin

	always @( posedge sys_clk or posedge sys_rst )begin
		if( sys_rst )
			vlande_pritx_count[ii] <= 64'b0;
		else if(cnt_rst) 
			vlande_pritx_count[ii] <= 64'b0;
		else begin
			if( devlan_axis_intf.tvalid && devlan_axis_intf.tlast && pri == ii)
				vlande_pritx_count[ii] <= vlande_pritx_count[ii] + 64'd1;
			else
				vlande_pritx_count[ii] <= vlande_pritx_count[ii];
		end
	end
end
endgenerate

endmodule
