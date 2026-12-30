class dma_tx_buffer;
    // bit         sop;
    // bit         eop;
    // bit         asm_els;//1: asm, 0: els
    // bit[24:0]   buf_length;

    // bit[6:0]    fc_priority;
    // bit[23:0]   msg_length;
    // bit[7:0]    channel;


    bit         sop                         ;
    bit         eop                         ;
    bit [5:0]   dscp                        ;
    bit [16:0]  buf_length                  ;
    bit [15:0]  dip                         ;
    bit [15:0]  sip                         ;
    bit [20:0]  msg_length                  ;
    bit [8:0]   flow_id                     ;

    rand bit[7:0]    payload[];

    function new();
    endfunction


    function void clr();
        sop=0;
        eop=0;
        payload='{};
        buf_length=0;
        msg_length=0;
    endfunction

    function void pack_buf(int data_len);
        bit[31:0] w0;
        bit[31:0] w1;
        bit[31:0] w2;
        bit[31:0] w3;
        //buf_length=data_len+16;
        buf_length=data_len;
        w0={sop,eop,3'd0,dscp,4'd0,buf_length};
        w1={dip,sip};
        w2={11'd0,msg_length};
        w3=32'd0;
        this.randomize() with{
            payload.size==data_len+16;
            };

        {payload[0],payload[1],payload[2],payload[3]}=w0;
        {payload[4],payload[5],payload[6],payload[7]}=w1;
        {payload[8],payload[9],payload[10],payload[11]}=w2;
        {payload[12],payload[13],payload[14],payload[15]}=w3;

        if(payload.size() <= 1526) begin
            for (int i = 16; i < payload.size(); i++) begin
                payload[i] = i;   // 按字节递增：0x10,0x11,0x12...
            end
        end else begin
            // 长消息也按字节递增（原来按32bit字递增 00 00 00 04 / 00 00 00 05...）
            for (int i = 16; i < payload.size(); i++) begin
                payload[i] = i;   // bit[7:0]截断，每字节+1，0xFF后回绕到0x00
            end
        end
    endfunction

    function void print(int idx);
        $display("TX Buffer[%0d]: priority=%h,Buf_Length=%0d bytes, msg_length=%0d bytes, SOP-EOP=%b-%b, @%t",idx,dscp,buf_length,msg_length,sop,eop,$realtime);
        for(int i=0;i<16;i++)
        begin
            $write("%2h ",payload[i]);
            if(i==15) $write(" -  ");
        end
        $write("\n");

        // for(int i=0;i<payload.size();i++)
        // begin
        //     $write("%2h ",payload[i]);
        //     if(i==payload.size()-1) $write(" -  ");
        // end
        // $write("\n");
        
    endfunction


endclass
