class pkt_description;
    bit         sof;
    bit         eof;
    bit[5:0]    dscp;
    bit[3:0]    si;     // 用于输出端口映射
    bit[19:0]   length;

    bit[15:0]   dport;
    bit[15:0]   channel;

    bit[31:0]   dip;
    bit[47:0]   dmac;

    bit[15:0]   streamid;
    bit[63:0]   pa;//physical address

    bit[7:0]    data[];

    function void clr();
        sof=0;
        eof=0;
        dscp=0;
        si=0;
        length=0;
        dport=0;
        channel=0;
        dip=0;
        dmac = 0;
        streamid = 0;
        pa=64'h0;
        data.delete;
    endfunction

    function void pack();
        bit[31:0] w[8];
        w[0]={sof,eof,dscp,si,length};
        w[1]={dport,channel};
        w[2]=dip;
        w[3] = dmac[31:0];
        w[4] = {streamid[15:0],dmac[47:32]};


        data=new[PKT_DSC_SIZE];

		{data[3], data[2], data[1], data[0]}    = w[0];
        {data[7], data[6], data[5], data[4]}    = w[1];
        {data[11],data[10],data[9], data[8]}    = w[2];
        {data[15],data[14],data[13], data[12]}  = w[3];
        {data[19],data[18],data[17], data[16]}  = w[4];
        {data[23],data[22],data[21],data[20]}   = pa[31:0];
        {data[27],data[26],data[25],data[24]}   = pa[63:32];       

        // if(f==1'b0)
        // begin
        //     {data[15],data[14],data[13],data[12]}=pa[31:0];
        //     {data[19],data[18],data[17],data[16]}=pa[63:32];
        // end
    endfunction

    function void print();
        string msg;
        msg=$sformatf("packet descriptor: sof=%b, eof=%b, dscp=%6b, length=%0d, dport=0x%4h, dip=0x%8h, PA=0x%h",sof,eof,dscp,length,dport,dip,pa);
        $display(msg);
    endfunction

endclass
