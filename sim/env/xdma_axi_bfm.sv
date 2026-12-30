  task axi_trans_read(
        input bit[AXI_ADR_WIDTH-1:0]         src_addr,
        input int                            len,
        output  bit[7:0]                     data[]
      );
        int arlen_q[$];
        bit[AXI_ADR_WIDTH-1:0]         araddr;
        bit[AXI_ADR_WIDTH-1:0]         araddr_q[$];
        int idx;
        int first_burst_size;
        int byte_num;
        int burst_num;
        byte_num=len;
        araddr=src_addr;
        data=new[len];
        first_burst_size=4096-araddr[11:0];
        if(len<first_burst_size)
            first_burst_size=len;
        arlen_q.push_back(first_burst_size);
        araddr_q.push_back(araddr);
        byte_num=byte_num-first_burst_size;
        araddr[11:0]=12'h0;
        while(byte_num>0)
        begin
            araddr+=4096;
            araddr_q.push_back(araddr);
            if(byte_num>4096)
            begin
                arlen_q.push_back(4096);
                byte_num=byte_num-4096;
            end
            else
            begin
                arlen_q.push_back(byte_num);
                byte_num=0;
            end
        end
        idx=0;
        burst_num=araddr_q.size();
        for(int burst_cnt=0;burst_cnt<burst_num;burst_cnt++)
        begin
            int arlen,cycle_num,cycle_cnt;
            araddr=araddr_q.pop_front();
            arlen=arlen_q.pop_front();
            cycle_num=arlen/STRB_WIDTH;
            if(arlen%STRB_WIDTH!=0)
                cycle_num++;
            while(axi_mst_vif.m_axi_arready==0)
                @(posedge axi_mst_vif.aclk);
            #1ps;
            axi_mst_vif.m_axi_araddr=araddr;
            axi_mst_vif.m_axi_arid=0;
            axi_mst_vif.m_axi_arvalid=1'b1;
            axi_mst_vif.m_axi_arlen=cycle_num-1;
            axi_mst_vif.m_axi_arsize=$clog2(STRB_WIDTH);
            axi_mst_vif.m_axi_arburst=2'b01;
            axi_mst_vif.m_axi_arprot=3'h0;
            axi_mst_vif.m_axi_arlock=1'b0;
            axi_mst_vif.m_axi_arcache=4'h3;
            @(posedge axi_mst_vif.aclk);
            #1ps;
            axi_mst_vif.m_axi_arvalid=1'b0;
            axi_mst_vif.m_axi_rready=1'b1;
            while((axi_mst_vif.m_axi_rvalid & axi_mst_vif.m_axi_rready)==0)
               @(posedge axi_mst_vif.aclk);
            cycle_cnt=0;
            while(cycle_cnt<cycle_num)
            begin
                bit[DATA_WIDTH-1:0] rdata;
                @(negedge axi_mst_vif.aclk);
                rdata=axi_mst_vif.m_axi_rdata;
                if(axi_mst_vif.m_axi_rvalid & axi_mst_vif.m_axi_rready)
                begin
                    if(burst_cnt==0)
                    begin
                        if(cycle_cnt==0)
                        begin
                            int beat_1st_start;
                            beat_1st_start=araddr%STRB_WIDTH;
                            for(int i=beat_1st_start;i<STRB_WIDTH;i++)
                                data[idx++]=rdata[8*i +: 8];
                        end
                        else
                        begin
                            for(int i=0;i<STRB_WIDTH;i++)
                                data[idx++]=rdata[8*i +: 8];
                        end
                    end
                    else if(burst_cnt==burst_num-1)
                    begin
                        if(cycle_cnt==cycle_num-1)
                        begin
                            int beat_last_end;
                            beat_last_end=arlen%STRB_WIDTH;
                            for(int i=0;i<beat_last_end;i++)
                                data[idx++]=rdata[8*i +: 8];
                        end
                        else
                        begin
                            for(int i=0;i<STRB_WIDTH;i++)
                                data[idx++]=rdata[8*i +: 8];
                        end
                    end
                    else
                    begin
                        for(int i=0;i<STRB_WIDTH;i++)
                            data[idx++]=rdata[8*i +: 8];
                    end
                    cycle_cnt++;
                    if(cycle_cnt==cycle_num)
                    begin
                        if(axi_mst_vif.m_axi_rlast!=1)
                            `uvm_error("XDMA AXI BUS",$sformatf("axi_mst_vif.m_axi_rlast error! cycle_cnt=%0d",cycle_cnt))
                    end
                    if(axi_mst_vif.m_axi_rlast==1)
                    begin
                       if(axi_mst_vif.m_axi_rresp!=0)
                         `uvm_error("XDMA AXI BUS",$sformatf("axi_mst_vif.m_axi_rresp error!"))
                       if(cycle_cnt!=cycle_num)
                            `uvm_error("XDMA AXI BUS",$sformatf("axi_mst_vif.m_axi_rlast error!"))
                    end
                end
            end
        end
        if(idx!=len)
            `uvm_error("XDMA AXI BUS",$sformatf("len error"))
    endtask

  task axi_trans_write(
    input bit[AXI_ADR_WIDTH-1:0]         src_addr,
    input bit[AXI_ADR_WIDTH-1:0]         dst_addr,
    input bit[7:0]                       data[]
  );
    bit[AXI_ADR_WIDTH-1:0]  s_addr;
    bit[AXI_ADR_WIDTH-1:0]  d_addr;
    bit[AXI_ADR_WIDTH-1:0]  awaddr_q[$];
    bit[7:0]                awlen_q[$];
    bit[DATA_WIDTH-1:0]     wdata_q[$];
    bit[STRB_WIDTH-1:0]     wstrb_q[$];
    int idx;
    int byte_num;
    int burst_cnt;
    int burst_num;
    int burst_size;

    idx=0;
    s_addr=src_addr;
    d_addr=dst_addr;
    byte_num=data.size();
    while(idx<byte_num)
    begin
        int                   burst_size;
        int                   awlen;
        int                   burst_acc_trans_bytes;

        awaddr_q.push_back(d_addr);

        if(4096-d_addr[11:0]<=BURST_SIZE && 4096-s_addr[11:0]<=BURST_SIZE)
        begin
            if(4096-d_addr[11:0]<4096-s_addr[11:0])
                burst_size=4096-d_addr[11:0];
            else
                burst_size=4096-s_addr[11:0];
        end
        else if(4096-d_addr[11:0]<=BURST_SIZE)
            burst_size=4096-d_addr[11:0];
        else if(4096-s_addr[11:0]<=BURST_SIZE)
            burst_size=4096-s_addr[11:0];
        else
            burst_size=BURST_SIZE-s_addr%BURST_SIZE;

        if(byte_num-idx<burst_size)
            burst_size=byte_num-idx;

        awlen=0;
        burst_acc_trans_bytes=0;
        while(burst_acc_trans_bytes<burst_size)
        begin
                bit[DATA_WIDTH-1:0]     wdata;
                bit[STRB_WIDTH-1:0]     wstrb;
                int byte_start,beat_byte_num;
                wstrb={STRB_WIDTH{1'b1}};
                byte_start=d_addr%STRB_WIDTH;
                if(byte_start>0)//the first cycle of the burst
                begin
                    repeat(byte_start) wstrb=wstrb<<1;
                    if(burst_size<STRB_WIDTH-byte_start)
                    begin
                        int byte_end;
                        beat_byte_num=burst_size;
                        byte_end=byte_start+beat_byte_num-1;
                        for(int i=STRB_WIDTH-1;i>byte_end;i--)
                            wstrb[i]=1'b0;
                    end
                    else
                        beat_byte_num=STRB_WIDTH-byte_start;
                end
                else if(burst_size-burst_acc_trans_bytes<=STRB_WIDTH)//the last cycle of the burst
                begin
                    beat_byte_num=burst_size-burst_acc_trans_bytes;
                    repeat(STRB_WIDTH-beat_byte_num) wstrb=wstrb>>1;
                end
                else
                    beat_byte_num=STRB_WIDTH;

                wstrb_q.push_back(wstrb);
                wdata={DATA_WIDTH{1'b0}};
                for(int i=0;i<STRB_WIDTH;i++)
                begin
                    if(wstrb[i])
                        wdata[(i*8) +: 8]=data[idx++];
                end
                wdata_q.push_back(wdata);
                d_addr+=beat_byte_num;
                burst_acc_trans_bytes+=beat_byte_num;
                awlen++;
        end
        awlen_q.push_back(awlen);
        s_addr+=burst_size;
    end


    while(awlen_q.size()>0)
    begin
        bit                   bvalid;
        int                   awlen;

        bvalid=0;
        awlen=awlen_q.pop_front();
        @(posedge axi_mst_vif.aclk);
        #1ps;
        axi_mst_vif.m_axi_awaddr=awaddr_q.pop_front();
        axi_mst_vif.m_axi_awid=0;
        axi_mst_vif.m_axi_awlen=awlen-1;
        axi_mst_vif.m_axi_awsize=$clog2(STRB_WIDTH);
        axi_mst_vif.m_axi_awburst=2'b01;
        axi_mst_vif.m_axi_awprot=3'h0;
        axi_mst_vif.m_axi_awlock=1'b0;
        axi_mst_vif.m_axi_awcache=4'h3;
        axi_mst_vif.m_axi_wuser=0;
        while(axi_mst_vif.m_axi_awready==0)
        begin
            @(posedge axi_mst_vif.aclk);
        end
        #1ps;
        axi_mst_vif.m_axi_awvalid=1'b1;
        @(posedge axi_mst_vif.aclk);
        #1ps;
        axi_mst_vif.m_axi_bready=1;
        axi_mst_vif.m_axi_awvalid=1'b0;
        axi_mst_vif.m_axi_awlen=0;
    
        while(awlen>0)
        begin
            @(posedge axi_mst_vif.aclk);
            if(axi_mst_vif.m_axi_wready)
            begin
                #1ps;
                if(awlen==1)
                    axi_mst_vif.m_axi_wlast=1;
                else
                    axi_mst_vif.m_axi_wlast=0;
                axi_mst_vif.m_axi_wvalid=1;
                axi_mst_vif.m_axi_wstrb=wstrb_q.pop_front();
                axi_mst_vif.m_axi_wdata=wdata_q.pop_front();
                awlen--;
            end
        end
        @(posedge axi_mst_vif.aclk);
        #1ps;
        axi_mst_vif.m_axi_wvalid=0;
        axi_mst_vif.m_axi_wstrb=0;
        axi_mst_vif.m_axi_wuser=0;
        axi_mst_vif.m_axi_wdata=0;
        axi_mst_vif.m_axi_wlast=0;
        while(bvalid==0)
        begin
            @(posedge axi_mst_vif.aclk);
            bvalid=axi_mst_vif.m_axi_bvalid;
            if(bvalid)
            begin
                if(axi_mst_vif.m_axi_bresp!=2'b00)
                    $display("XDMA AXI Write Fail, Response is not OK");
                #1ps;
                axi_mst_vif.m_axi_bready=0;
            end
        end
    end
  endtask
