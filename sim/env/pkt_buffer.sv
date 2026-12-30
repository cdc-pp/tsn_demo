typedef class pkt_buffer;
class pkt_buffer;
    bit       	sof;
    bit       	eof;
    bit[5:0]  	pri;
	bit[3:0]	netf;

    bit[3:0]  	num_4k;
    bit[15:0] 	length;

    bit[15:0] 	sport;
    bit[15:0] 	channel;

    bit[31:0] 	sip;

    bit[15:0] 	ip_id;
    bit[15:0] 	offset;

    bit[7:0]    data[];
    bit[31:0]   buf_len;

    string      error_info;

    function new();
    endfunction

    function bit compare(pkt_buffer pb);
        if(this.sof!=pb.sof) 
        begin
            error_info=$sformatf("Packet Buffer sof Compare Error! EXP=%b, but ACT=%b",this.sof,pb.sof);
            return 0;
        end
        if(this.eof!=pb.eof) 
        begin
            error_info=$sformatf("Packet Buffer eof Compare Error! EXP=%b, but ACT=%b",this.eof,pb.eof);
            return 0;
        end
        if(this.pri!=pb.pri) 
        begin
            error_info=$sformatf("Packet Buffer pri Compare Error! EXP=%3b, but ACT=%3b",this.pri,pb.pri);
            return 0;
        end
        if(this.length!=pb.length) 
        begin
            error_info=$sformatf("Packet Buffer length Compare Error! EXP=%0d, but ACT=%0d",this.length,pb.length);
            return 0;
        end
        if(this.sport!=pb.sport) 
        begin
            error_info=$sformatf("Packet Buffer sport Compare Error! EXP=0x%h, but ACT=0x%h",this.sport,pb.sport);
            return 0;
        end
        if(this.channel!=pb.channel) 
        begin
            error_info=$sformatf("Packet Buffer channel Compare Error! EXP=%0d, but ACT=%0d",this.channel,pb.channel);
            return 0;
        end
        if(this.sip!=pb.sip) 
        begin
            error_info=$sformatf("Packet Buffer sip Compare Error! EXP=0x%h, but ACT=0x%h",this.sip,pb.sip);
            return 0;
        end
        if(this.ip_id!=pb.ip_id) 
        begin
            error_info=$sformatf("Packet Buffer ip_id Compare Error! EXP=0x%h, but ACT=0x%h",this.ip_id,pb.ip_id);
            return 0;
        end
        if(this.offset!=pb.offset) 
        begin
            error_info=$sformatf("Packet Buffer offset Compare Error! EXP=0x%h, but ACT=0x%h",this.offset,pb.offset);
            return 0;
        end
        if(this.num_4k!=pb.num_4k) 
        begin
            error_info=$sformatf("Packet Buffer num_4k Compare Error! EXP=0x%h, but ACT=0x%h",this.num_4k,pb.num_4k);
            return 0;
        end
        if(this.buf_len!=pb.buf_len) 
        begin
            error_info=$sformatf("Packet Buffer buf_len Compare Error! EXP=%0d, but ACT=%0d",this.buf_len,pb.buf_len);
            return 0;
        end
        if(this.data.size!=pb.data.size) 
        begin
            error_info=$sformatf("Packet Buffer data_size Compare Error! EXP=%0d, but ACT=%0d",this.data.size,pb.data.size);
            return 0;
        end
        for(int i=16;i<length+16;i++)
            if(this.data[i]!=pb.data[i])
            begin
                error_info=$sformatf("Packet Buffer Data[%0d] Compare Error! EXP=%2h, but ACT=%2h",i,this.data[i],pb.data[i]);
                return 0;
            end
        return 1;
    endfunction


    function void clr();
        sof=0;
        eof=0;
        length=0;
        buf_len=0;
        channel=0;
        pri=0;
        netf=0;
        sip=0;
        sport=0;
        data.delete;
    endfunction


    function void pack_buf(int data_len);
        bit[31:0] w[4];
        length=data_len;
        w[0]={sof,eof,pri,netf,num_4k,length};
        w[1]={sport,channel};
        w[2]=sip;
        w[3]={ip_id,offset};

        buf_len=data_len+16;
        buf_len={buf_len[31:4],4'h0} + 16*(|buf_len[3:0]);

        data=new[buf_len];

		{data[3], data[2], data[1], data[0]} =w[0];
        {data[7], data[6], data[5], data[4]} =w[1];
        {data[11],data[10],data[9], data[8]} =w[2];
        {data[15],data[14],data[13],data[12]}=w[3];
    endfunction

    function void unpack_buf(bit[7:0] d[16]);
        bit[31:0] w[4];
	    w[0]={d[3], d[2], d[1], d[0]} ;
	    w[1]={d[7], d[6], d[5], d[4]} ;
	    w[2]={d[11],d[10],d[9], d[8]} ;
	    w[3]={d[15],d[14],d[13],d[12]};
	   
        sof=w[0][31];
        eof=w[0][30];
        pri=w[0][29:24];
		netf= w[0][23:20];

        num_4k=w[0][19:16];
        length=w[0][15:0];

        {sport,channel}=w[1];
        sip=w[2];
        ip_id=w[3][31:16];
        offset=w[3][15:0];

        buf_len=(length[15:4]+|length[3:0])*16+16;
        data=new[buf_len];
        for(int i=0;i<16;i++)
            data[i]=d[i];
    endfunction

    function void print(string prefix="");
        int print_len;
        print_header(prefix);
        if(buf_len>PAGE_SIZE)//Buf Length error, avoiding printing a lots of useless information
        begin
            //$display("buf length=%0d, is extremely oversize, TB will ONLY print the first 64 bytes of the buf.",buf_len);
            print_len=64;
        end
        else
            print_len=length+16;

        for(int i=0;i<print_len;i++)
        begin
            $write("%2h ",data[i]);
            if((i+1)%16==0) $write("\n");
            else if((i+1)%8==0) $write(" -  ");
        end
        $write("\n");

    endfunction

    function void print_header(string prefix="");
        int print_len;
        $display("%s Packet Buffer: Channel=%0d, sof-eof=%b-%b, Priority=%3b, src-Port=0x%h, src-IP=0x%h, Buf_Length=%0d bytes, pld_length=%0d bytes, ip_id=0x%h, ip_offset=0x%h, 4K Buffers=%0d",
                    prefix,channel,sof,eof,pri,sport,sip,buf_len,length,ip_id,offset,num_4k);
    endfunction
endclass
