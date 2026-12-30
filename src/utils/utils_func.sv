`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2025/03/10 19:27:23
// Design Name:
// Module Name: utils_func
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

package utils_func;

function[7:0] ret_ones_loc;
input[31:0]     d;
integer         ii;
begin
    for( ii=31; ii>=0; ii=ii-1 )begin
        if(d[ii])
            ret_ones_loc = (ii);
    end
end
endfunction

function[7:0] ret_zero_loc;
input[31:0]     d;
integer         ii;
begin
    for(ii=0;ii<32;ii=ii+1)begin
        if( d[31-ii] == 1'b0)
            ret_zero_loc = (31-ii);
    end
end
endfunction

function [31:0] ret_page_size;
input[7:0]      sz_inx;
begin
    case(sz_inx)
        4'd0  : begin ret_page_size = 32'd256;      end
        4'd1  : begin ret_page_size = 32'd512;      end
        4'd2  : begin ret_page_size = 32'd1024;     end
        4'd3  : begin ret_page_size = 32'd2048;     end
        4'd4  : begin ret_page_size = 32'd4096;     end
        4'd5  : begin ret_page_size = 32'd8192;     end
        4'd6  : begin ret_page_size = 32'd16384;    end
        4'd7  : begin ret_page_size = 32'd32768;    end
        4'd8  : begin ret_page_size = 32'd65536;    end
        4'd9  : begin ret_page_size = 32'd131072;   end
        4'd10 : begin ret_page_size = 32'd262144;   end
        4'd11 : begin ret_page_size = 32'd524288;   end //8M
        4'd12 : begin ret_page_size = 32'd1048576;  end
    endcase
end
endfunction

function [15:0] reverse_2Byte;
    input[15:0]     data_in_Byte;
    begin
        reverse_2Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8]
        };
    end
endfunction

function [23:0] reverse_3Byte;
    input[23:0]     data_in_Byte;
    begin
        reverse_3Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16]
        };
    end
endfunction

function [31:0] reverse_4Byte;
    input[31:0]     data_in_Byte;
    begin
        reverse_4Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16],
                data_in_Byte[31:24]
        };
    end
endfunction

function [31:0] reverse_4Byte_keep;
    input[31:0]     data_in_Byte;
    input[ 3:0]     data_in_keep;
    begin
        case(data_in_keep)
            4'hF : reverse_4Byte_keep = {data_in_Byte[7:0], data_in_Byte[15:8], data_in_Byte[23:16], data_in_Byte[31:24]};
            4'hE : reverse_4Byte_keep = {data_in_Byte[15:8], data_in_Byte[23:16], data_in_Byte[31:24], data_in_Byte[7:0]};
            4'hC : reverse_4Byte_keep = {data_in_Byte[23:16], data_in_Byte[31:24], data_in_Byte[15:0]};
            4'h8 : reverse_4Byte_keep = data_in_Byte;
            default: reverse_4Byte_keep = data_in_Byte;
        endcase
    end
endfunction

function [39:0] reverse_5Byte;
    input[39:0]     data_in_Byte;
    begin
        reverse_5Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16],
                data_in_Byte[31:24],
                data_in_Byte[39:32]
        };
    end
endfunction

function [47:0] reverse_6Byte;
    input[47:0]     data_in_Byte;
    begin
        reverse_6Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16],
                data_in_Byte[31:24],
                data_in_Byte[39:32],
                data_in_Byte[47:40]
        };
    end
endfunction

function [63:0] reverse_8Byte;
    input[63:0]     data_in_Byte;
    begin
        reverse_8Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16],
                data_in_Byte[31:24],
                data_in_Byte[39:32],
                data_in_Byte[47:40],
                data_in_Byte[55:48],
                data_in_Byte[63:56]
        };
    end
endfunction

function [127:0] reverse_16Byte;
    input[127:0]     data_in_Byte;
    begin
        reverse_16Byte = {
                data_in_Byte[7:0],
                data_in_Byte[15:8],
                data_in_Byte[23:16],
                data_in_Byte[31:24],
                data_in_Byte[39:32],
                data_in_Byte[47:40],
                data_in_Byte[55:48],
                data_in_Byte[63:56],
                data_in_Byte[71:64],
                data_in_Byte[79:72],
                data_in_Byte[87:80],
                data_in_Byte[95:88],
                data_in_Byte[103:96],
                data_in_Byte[111:104],
                data_in_Byte[119:112],
                data_in_Byte[127:120]
        };
    end
endfunction

function [63:0] reverse_64b;
  input [63:0]   data;
  integer        i;
    begin
        for (i = 0; i < 64; i = i + 1) begin
            reverse_64b[i] = data[63 - i];
        end
    end
endfunction


function [31:0] reverse_32b;
  input [31:0]   data;
  integer        i;
    begin
        for (i = 0; i < 32; i = i + 1) begin
            reverse_32b[i] = data[31 - i];
        end
    end
endfunction

function [15:0] reverse_16b;
  input [15:0]   data;
  integer        i;
    begin
        for (i = 0; i < 16; i = i + 1) begin
            reverse_16b[i] = data[15 - i];
        end
    end
endfunction


function [7:0] reverse_8b;
  input [7:0]   data;
  integer        i;
    begin
        for (i = 0; i < 8; i = i + 1) begin
            reverse_8b[i] = data[7 - i];
        end
    end
endfunction

function [3:0] reverse_4b;
  input [3:0]   data;
  integer        i;
    begin
        for (i = 0; i < 4; i = i + 1) begin
            reverse_4b[i] = data[3 - i];
        end
    end
endfunction

function [63:0] reverse_8Byte_8b;
	input[63:0]		data_in_8Byte_8b;
	begin
		reverse_8Byte_8b = {
			reverse_8b(data_in_8Byte_8b[63:56]), 
			reverse_8b(data_in_8Byte_8b[55:48]), 
			reverse_8b(data_in_8Byte_8b[47:40]), 
			reverse_8b(data_in_8Byte_8b[39:32]), 
			reverse_8b(data_in_8Byte_8b[31:24]),
			reverse_8b(data_in_8Byte_8b[23:16]), 
			reverse_8b(data_in_8Byte_8b[15:8]), 
			reverse_8b(data_in_8Byte_8b[7:0])
		};
	end
endfunction

function [5:0] count_ones_32b;
    input[31:0]     data;
    begin
        count_ones_32b =    data[0] + data[1] + data[2] + data[3] + data[4] + data[5] + data[6] +
                            data[7] + data[8] + data[9] + data[10] + data[11] + data[12] + data[13] +
                            data[14] + data[15] + data[16] + data[17] + data[18] + data[19] + data[20] +
                            data[21] + data[22] + data[23] + data[24] + data[25] + data[26] + data[27] +
                            data[28] + data[29] + data[30] + data[31];
    end
endfunction

function [4:0] count_ones_16b;
    input[15:0]     data;
    begin
        count_ones_16b = data[0] + data[1] + data[2] + data[3] + data[4] + data[5] + data[6] + data[7] + data[8] +
                                data[9] + data[10] + data[11] + data[12] + data[13] + data[14] + data[15];
    end
endfunction

function [4:0] count_ones_8b;
    input[7:0]      data;
    begin
        count_ones_8b = data[0] + data[1] + data[2] + data[3] + data[4] + data[5] + data[6] + data[7];
    end
endfunction

function [31:0] set_ones_32b;
    input[5:0]          val;
    begin
        case(val)
            6'd1  : begin set_ones_32b = 32'h0000_0001; end
            6'd2  : begin set_ones_32b = 32'h0000_0003; end
            6'd3  : begin set_ones_32b = 32'h0000_0007; end
            6'd4  : begin set_ones_32b = 32'h0000_000F; end
            6'd5  : begin set_ones_32b = 32'h0000_001F; end
            6'd6  : begin set_ones_32b = 32'h0000_003F; end
            6'd7  : begin set_ones_32b = 32'h0000_007F; end
            6'd8  : begin set_ones_32b = 32'h0000_00FF; end
            6'd9  : begin set_ones_32b = 32'h0000_01FF; end
            6'd10 : begin set_ones_32b = 32'h0000_03FF; end
            6'd11 : begin set_ones_32b = 32'h0000_07FF; end
            6'd12 : begin set_ones_32b = 32'h0000_0FFF; end
            6'd13 : begin set_ones_32b = 32'h0000_1FFF; end
            6'd14 : begin set_ones_32b = 32'h0000_3FFF; end
            6'd15 : begin set_ones_32b = 32'h0000_7FFF; end
            6'd16 : begin set_ones_32b = 32'h0000_FFFF; end
            6'd17 : begin set_ones_32b = 32'h0001_FFFF; end
            6'd18 : begin set_ones_32b = 32'h0003_FFFF; end
            6'd19 : begin set_ones_32b = 32'h0007_FFFF; end
            6'd20 : begin set_ones_32b = 32'h000F_FFFF; end
            6'd21 : begin set_ones_32b = 32'h001F_FFFF; end
            6'd22 : begin set_ones_32b = 32'h003F_FFFF; end
            6'd23 : begin set_ones_32b = 32'h007F_FFFF; end
            6'd24 : begin set_ones_32b = 32'h00FF_FFFF; end
            6'd25 : begin set_ones_32b = 32'h01FF_FFFF; end
            6'd26 : begin set_ones_32b = 32'h03FF_FFFF; end
            6'd27 : begin set_ones_32b = 32'h07FF_FFFF; end
            6'd28 : begin set_ones_32b = 32'h0FFF_FFFF; end
            6'd29 : begin set_ones_32b = 32'h1FFF_FFFF; end
            6'd30 : begin set_ones_32b = 32'h3FFF_FFFF; end
            6'd31 : begin set_ones_32b = 32'h7FFF_FFFF; end
            6'd32 : begin set_ones_32b = 32'hFFFF_FFFF; end
        endcase
    end
endfunction

endpackage

