`timescale 1ns/1ps
module tb_ipv4_csum;
  logic [15:0] w[0:9];
  wire [15:0] csum;
  ipv4_hdr_checksum_parallel #(.HDR_WORD_CNT(10)) dut(.hdr_word(w),.hdr_checksum(csum));
  function automatic [15:0] ref_csum();
    logic [31:0] s; int i;
    begin
      s=0; for(i=0;i<10;i++) s=s+w[i];
      while(s>>16) s=(s&32'hffff)+(s>>16);
      ref_csum=~s[15:0];
    end
  endfunction
  integer i,j,errors=0;
  logic [15:0] exp;
  initial begin
    // corner patterns
    for(i=0;i<10000;i++) begin
      if(i==0) for(j=0;j<10;j++) w[j]=16'h0000;
      else if(i==1) for(j=0;j<10;j++) w[j]=16'hffff;
      else if(i==2) for(j=0;j<10;j++) w[j]=(j==0)?16'hffff:16'h0000;
      else if(i==3) begin for(j=0;j<10;j++) w[j]=16'h8000; end
      else for(j=0;j<10;j++) w[j]=$urandom_range(0,65535);
      #1; exp=ref_csum();
      if(csum!==exp) begin
        if(errors<10) $display("FAIL i=%0d got=%04h exp=%04h w0=%04h w1=%04h",i,csum,exp,w[0],w[1]);
        errors++;
      end
    end
    $display("IPv4_CSUM_TEST vectors=10000 errors=%0d %s",errors, errors==0?"ALL_PASS":"FAIL");
    $finish;
  end
endmodule
