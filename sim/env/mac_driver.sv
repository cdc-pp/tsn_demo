class mac_driver extends uvm_component;

    `uvm_component_utils(mac_driver)

    int pfc_timer[8];
    eth_pkt_item tx_pkt_q[$];
    eth_pkt_item tx_pri_q[8][$];
    eth_pkt_item tx_chn_q[RX_CHANNEL_NUM][$];
    eth_pkt_item tx_pkt;
    real          ts_gap;
    real          ts0;
    real          bandwidth;
    bit           start=0;
    int           tx_pkt_cnt;
    int           chn_pkt_cnt[RX_CHANNEL_NUM];
    bit[63:0]     tx_bytes;
    bit[7:0]      tx_en=8'hff;
    bit[RX_CHANNEL_NUM-1:0] chn_en={RX_CHANNEL_NUM{1'b1}};
    string        vif_name;

    virtual mac_intf vif;
    
    function new(string name="",uvm_component parent=null);
        super.new(name,parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db#(virtual mac_intf)::get(this,"",vif_name,vif))
            `uvm_fatal("Get Interface","get interface fail!")
    endfunction

    task run_phase(uvm_phase phase);
        run;
    endtask

    task run();
        wait(start==1);
        while(1)
        begin
            if(get_pkt())
            begin
                tx_pkt_cnt++;
                driver(tx_pkt);
            end
            else
            begin
                @(posedge vif.clk);
                #1ps;
                vif.rx_axis_tvalid=0;
                vif.rx_axis_tdata=0;
                vif.rx_axis_tlast=0;
                vif.rx_axis_tkeep=0;
            end
        end
    endtask

    function bit get_pkt();
        if(tx_pkt_q.size>0)
        begin
            tx_pkt=tx_pkt_q.pop_front();
            return 1;
        end
        for(int pri=7;pri>=0;pri--)
        begin
            if(tx_pri_q[pri].size>0 && tx_en[pri]==1'b1)
            begin
                tx_pkt=tx_pri_q[pri].pop_front();
                return 1;
            end
        end
        for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
        begin
            if(tx_chn_q[chn].size>0 && chn_en[chn]==1'b1)
            begin
                tx_pkt=tx_chn_q[chn].pop_front();
                return 1;
            end
        end
        return 0;
    endfunction

    task driver(eth_pkt_item pkt);
        int idx;
        int wait_cnt;
        int pkt_len;
        int chn;
        bit[7:0] bubble;
        bit[7:0] tx_data[];
        chn=pkt.channel;
        pkt_len=pkt.pkt_len;//without FCS
        tx_data=new[pkt_len];
        for(int i=0;i<pkt_len;i++)
            tx_data[i]=pkt.pkt_data[i];
        if(tx_bytes==0)
            ts0=$realtime;
        tx_bytes+=pkt_len;
        while(idx<pkt_len)
        begin
           @(posedge vif.clk);
           #100ps;
           
           vif.rx_axis_tdata=shift_data(tx_data,idx);
           vif.rx_axis_tkeep=8'hff;
           vif.rx_axis_tvalid=1;

           if(idx==pkt_len)
           begin
               vif.rx_axis_tlast=1;
               if(pkt_len%8 > 0)
                 repeat(8-pkt_len%8) vif.rx_axis_tkeep=vif.rx_axis_tkeep>>1;
           end
        end
        ts_gap=$realtime-ts0;
        bandwidth=1000*tx_bytes/ts_gap;
        chn_pkt_cnt[chn]++;
        $display("%s has sent No.%0d packet(start from 1), length=%0d bytes. Channel[%0d].%0d. Port bandwidth=%f MBps, @ %t", get_full_name(),tx_pkt_cnt,pkt_len,chn,chn_pkt_cnt[chn],bandwidth,$realtime);
        repeat(pkt.gap)
        begin
            @(posedge vif.clk);
            #100ps;
            vif.rx_axis_tvalid=0;
            vif.rx_axis_tdata=0;
            vif.rx_axis_tlast=0;
            vif.rx_axis_tkeep=0;
        end
    endtask

    function bit[63:0] shift_data(input bit[7:0] data[], ref int idx);
        bit[63:0] d;
        if(data.size==0)
            `uvm_fatal(get_full_name(),"TB Error")
        for(int i=0;i<8;i++)
        begin
            d=d>>8;
            if(idx<data.size)
                d[63:56]=data[idx++];
            else
                d[63:56]=8'hbd;
        end
        return d;
    endfunction

endclass
