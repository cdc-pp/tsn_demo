class page;
    page_domain   p_d;
    bit[63:0]   address;
    int  unsigned page_size;
    int  chn;
    int  idx;

    bit[7:0]    payload[];

    function new(page_domain p_d, bit[63:0] address,int chn,int idx,int ps=16);
        this.p_d=p_d;
        this.address=address;
        this.chn=chn;
        this.idx=idx;
        case(p_d)
            REASSEM:        page_size=REASSEM_PAGE_SIZE;
            TX:             page_size=16;
            RX:             page_size=PAGE_SIZE;
            TX_WPTR:        page_size=ps;
            TX_RPTR:        page_size=ps;
            RX_WPTR:        page_size=ps;
            RX_RPTR:        page_size=ps;
            TX_PKT_DSC:     page_size=ps;
            TX_PA_LIST:     page_size=ps;
            RX_PA_LIST:     page_size=ps;
            REASSEM_PA_LIST:page_size=ps;
            REASSEM_FLAG:   page_size=REASSEM_FLAG_PAGE_SIZE;
        endcase
        payload=new[page_size];
    endfunction

    function void reset_page(int data_len);
        if(data_len<16)
            page_size=16;
        else
            page_size=data_len;
        page_size=2**($clog2(page_size));
        payload.delete();
        payload=new[page_size];
    endfunction

    function void load_page(int ptr_offset,ref bit[7:0] byte_q[$]);
        int len,offset;
        offset=ptr_offset;
        if(byte_q.size>page_size-offset*16)
            len=page_size-offset*16;
        else
            len=byte_q.size;
        for(int i=0;i<len;i++)
            payload[offset*16+i]=byte_q.pop_front();
    endfunction

    function void unload_page(inout int ptr_offset, inout int r_len, ref bit[7:0] byte_q[$]);
        int len,offset;
        offset=ptr_offset;
        if(r_len>page_size-offset*16)
            len=page_size-offset*16;
        else
            len=r_len;
        for(int i=0;i<len;i++)
            byte_q.push_back(payload[offset*16+i]);
        offset+=len/16;
        ptr_offset=offset;
        r_len=r_len-len;
    endfunction

    function void print(string prefix="");
        string msg;
        msg=$sformatf("%s Page[%0d][%0d]: Page Size=%0d, Start Address=0x%h",p_d.name,chn,idx,page_size,address);
        $display("%s %s @%t",prefix,msg,$realtime);

        //if(prefix!="")
        //begin
        //    integer file_handle;
        //    file_handle=$fopen({prefix,".txt"},"a");
        //    $fwrite(file_handle,"%s\n",msg);
        //    $fclose(file_handle);
        //end
    endfunction

endclass
