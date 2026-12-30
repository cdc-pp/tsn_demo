class xgmii_monitor extends uvm_component;

    `uvm_component_utils(xgmii_monitor)

    virtual xgmii_intf vif;
    string  vif_name;

    eth_pkt_item rx_pkt_q[$];//IP

    int         rx_ip_pkt_cnt;
    int         rx_arp_pkt_cnt;
    int         rx_avpt_pkt_cnt;
    bit[31:0]   port_pkts;
    bit[63:0]   port_bytes;
    real        sof_ts;
    real        port_ts0;

    function new(string name, uvm_component parent);
        super.new(name,parent);
    endfunction

    task run_phase(uvm_phase phase);
        receive_pkt();
    endtask

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db #(virtual xgmii_intf)::get(this,"",vif_name,vif))
            `uvm_fatal("Get Interface","Getting XGMII interface Failure")
    endfunction

    task receive_pkt();
        bit[7:0]  rxd[8];
        bit[7:0]  rxc;
        bit[3:0]  lane;
        int       idle_cnt;
        int       idx;
        bit[7:0]  rx_data_q[$];
        
        while(1)
        begin
            @(posedge vif.clk);
            {rxd[7],rxd[6],rxd[5],rxd[4],rxd[3],rxd[2],rxd[1],rxd[0]}=vif.rxd;
            rxc=vif.rxc;
            for(lane=0;lane<8;lane++)
            begin
                if(rxc[lane]==1'b0)
                begin
                    rx_data_q.push_back(rxd[lane]);
                end
                else
                begin
                    idle_cnt++;
                    if(rxd[lane]==XGMII_CTRL_START)
                    begin
                        sof_ts=$realtime;
                        port_pkts++;
                        if(port_pkts==1)
                            port_ts0=$realtime;
                        if(lane==0 || lane==4)
                        begin
                            idx=0;
                            rx_data_q='{};
                        end
                        else
                            `uvm_error("XGMII_MONITOR",$sformatf("XGMII BUS ERROR, lane=%0d, rxd=%2h,rxc=%2h",lane,rxd[lane],rxc[lane]))
                        if(idle_cnt<12)
                            `uvm_error("XGMII_MONITOR",$sformatf("XGMII BUS ERROR, packet gap=%0d, is less than 12 bytes",idle_cnt))
                        idle_cnt=0;
                    end
                    if(rxd[lane]==XGMII_CTRL_TERMINATE)
                    begin
                        bit[7:0] pre_pattern;
                        int      pre_len;
                        //$write("XGMII MONITOR: Preamles + SFD(Start of Frame Delimiter) :");
                        pre_pattern=rx_data_q.pop_front();
                        pre_len++;
                        //$write("%2h ",pre_pattern);
                        while(pre_pattern!=ETHERNET_SFD)
                        begin
                            if(rx_data_q.size>0)
                            begin
                                pre_pattern=rx_data_q.pop_front();
                                pre_len++;
                                //$write("%2h ",pre_pattern);
                                if(pre_len>8)
                                begin
                                    `uvm_error("XGMII_MONITOR","Preamles + SFD is greater than 8!")
                                    break;
                                end
                            end
                            else
                            begin
                                `uvm_error("XGMII_MONITOR","XGMII RX ERROR, there is no SFD untill rx_data_q is empty")
                                break;
                            end
                        end
                        //$write("\n");
                        if(rx_data_q.size<64)
                            `uvm_error("XGMII_MONITOR",$sformatf("XGMII RX ERROR, packet size=%0d, is less than 64 bytes, be dropped by TestBench",rx_data_q.size))
                        else
                        begin
                            eth_pkt_item rx_pkt;
                            real gap,bandwidth,pps;
                            bit[31:0] exp_fcs,rx_fcs;
                            rx_pkt=eth_pkt_item::type_id::create("rx_pkt");
                            rx_pkt.pkt_len=rx_data_q.size-4;//without fcs
                            port_bytes+=rx_data_q.size;//include fcs
                            gap=$realtime-port_ts0;
                            bandwidth=port_bytes*1000.0/gap;
                            pps=port_pkts*1000000.0/gap;
                            rx_pkt.pkt_data=new[rx_pkt.pkt_len];
                            for(int i=0;i<rx_pkt.pkt_len;i++)
                                rx_pkt.pkt_data[i]=rx_data_q.pop_front();
                            rx_fcs[7:0]  =rx_data_q.pop_front();
                            rx_fcs[15:8] =rx_data_q.pop_front();
                            rx_fcs[23:16]=rx_data_q.pop_front();
                            rx_fcs[31:24]=rx_data_q.pop_front();
                            exp_fcs=rx_pkt.fcs_cal();
                            if(rx_fcs==exp_fcs)
                                ;//$display("XGMII Monitor FCS Check OK!");
                            else
                                `uvm_error("XGMII MONITOR",$sformatf("FCS Check Error EXP=%8h, ACT=%8h",exp_fcs,rx_fcs))
                            //rx_pkt.save_pkt("xgmii_rx_pkts.hex");
                            rx_pkt.pkt_unpack();
                            rx_pkt.timestamp=sof_ts;
                            rx_pkt_q.push_back(rx_pkt);
                            if(rx_pkt.L2_type==IP)
                            begin
                                rx_ip_pkt_cnt++;
                                $display("%s gets %0d(start from 1) IP packets, Bandwith=%.6f MBps, %.6f Kpps. @ %t",vif_name,rx_ip_pkt_cnt,bandwidth,pps,$realtime);
                            end
                            if(rx_pkt.L2_type==ARP)
                            begin
                                rx_arp_pkt_cnt++;
                                $display("%s gets %0d(start from 1) ARP packets @ %t",vif_name,rx_arp_pkt_cnt,$realtime);
                            end
                            if(rx_pkt.L2_type==AVTP)
                            begin
                                rx_avpt_pkt_cnt++;
                                $display("%s gets %0d(start from 1) AVPT packets @ %t",vif_name,rx_avpt_pkt_cnt,$realtime);
                            end
                            if(rx_pkt.L2_type==PTP)
                                $display("%s gets a gPTP packet @ %t",vif_name,$realtime);
                            if(rx_pkt.L2_type==AUTH)
                                $display("%s gets a IEEE802.1x packet @ %t",vif_name,$realtime);
                        end
                    end
                    if(rxd[lane]==XGMII_CTRL_ERROR)
                        `uvm_fatal("XGMII_MONITOR","xgmii bus indicate ERROR")
                end
            end
        end
    endtask

endclass
