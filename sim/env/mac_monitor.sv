class mac_monitor extends uvm_component;

    localparam DATA_WIDTH = 64;
    localparam KEEP_WIDTH = DATA_WIDTH/8;
    `uvm_component_utils(mac_monitor)

    string vif_name;
    
    bit[7:0] rdy_invld=0;
    bit      set_ready_en=0;

    bit[DATA_WIDTH-1:0]    tx_data_q[$];
    eth_pkt_item  rx_pkt_q[$];
    bit [15:0]    data_len;
    bit[63:0]     port_bytes;
    real          port_ts0;
    real          sof_ts;

    int  unsigned   mute_cnt;

    int  unsigned   tx_pkt_cnt;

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
        fork
            gen_ready();
        join_none
        get_pkt();
    endtask

    task gen_ready();
        while(1)
        begin
            @(posedge vif.clk);
            #100ps;
            vif.tx_axis_tready=1;
        end
    endtask

    task get_pkt();
        string msg;
        while(1)
        begin
           @(negedge vif.clk);
           if(vif.tx_axis_tready==0)
               continue;
           if(mute_cnt<32'h7fff_fff0)
               mute_cnt++;
           if(vif.tx_axis_tvalid)
           begin
                bit[KEEP_WIDTH-1:0] keep;
                mute_cnt=0;
                if(data_len==0)
                begin
                    sof_ts=$realtime;
                    if(port_bytes==0)
                        port_ts0=$realtime;
                    else
                    begin
                        real delta_ts,bandwidth;
                        delta_ts=$realtime-port_ts0;
                        bandwidth=1000*port_bytes/delta_ts;
                        msg=$sformatf("Port Bandwidth=%f MBps, ",bandwidth);
                        bandwidth=1000000*(tx_pkt_cnt/delta_ts);
                        msg={msg,$sformatf("%f Kpps",bandwidth)};
                    end
                end
                keep=vif.tx_axis_tkeep;
                tx_data_q.push_back(vif.tx_axis_tdata);
                if(vif.tx_axis_tlast)
                begin
                    if(|keep==0)
                    begin
                        `uvm_error("MAC Monitor: BUS ERROR","tx_keep is all zeros.")
                        continue;
                    end
                    for(int i=0;i<KEEP_WIDTH;i++)
                    begin
                        if(keep[0]==1)
                        begin
                            data_len++;
                            keep=keep>>1;
                        end
                        else
                            break;
                    end

                    begin
                        eth_pkt_item tx_pkt;
                        tx_pkt=shift_data();
                        tx_pkt_cnt++;
                        if(tx_pkt.pkt_unpack()>0)
                        begin
                            rx_pkt_q.push_back(tx_pkt);
                            port_bytes+=data_len;
                        end
                        $display("%s Receive %0d(start from 1) packets, length=%0d bytes, %s. @ %t",get_full_name(),tx_pkt_cnt,data_len,msg,$realtime);
                    end
                    data_len=0;
                end
                else
                begin
                    if(&keep==0)
                        `uvm_error("MAC Monitor: BUS ERROR","tx_keep is not all ones when tvalid=1.")
                    data_len+=KEEP_WIDTH;
                end
           end
           else
               data_len=0;
       end
    endtask

    function eth_pkt_item shift_data();
        eth_pkt_item pkt;
        int q_size,idx;
        bit[DATA_WIDTH-1:0] data;
        pkt=eth_pkt_item::type_id::create("pkt");
        q_size=tx_data_q.size();
        pkt.pkt_len=data_len;
        pkt.pkt_data=new[data_len];
        for(int i=0;i<q_size;i++)
        begin
            data=tx_data_q.pop_front();
            for(int j=0;j<KEEP_WIDTH;j++)
            begin
                idx=KEEP_WIDTH*i+j;
                if(idx<data_len)
                    pkt.pkt_data[idx]=data[7:0];
                else
                    break;
                data=data>>8;
            end
        end
        return pkt;
    endfunction

endclass
