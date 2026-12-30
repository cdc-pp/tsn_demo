typedef enum{XGMII_ST_IDLE,XGMII_ST_START,XGMII_ST_DATA,XGMII_ST_TERMINATE,XGMII_ST_GAP} xgmii_driver_state;
class xgmii_driver extends uvm_component;

    `uvm_component_utils(xgmii_driver)

    virtual xgmii_intf vif;

    xgmii_driver_state drv_st;
    eth_pkt_item tx_pkt_q[$];
    eth_pkt_item arp_pkt_q[$];
    eth_pkt_item tx_pkt;
    int  tx_pkt_cnt;
    int  pre_idle=100;
    string vif_name;
    bit start;

    function new(string name, uvm_component parent);
        super.new(name,parent);
    endfunction

    task run_phase(uvm_phase phase);
        wait(start);
        drive_pkt();
    endtask

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if(!uvm_config_db #(virtual xgmii_intf)::get(this,"",vif_name,vif))
            `uvm_fatal("Get Interface","Getting XGMII interface Failure")
    endfunction

    function void add_fcs_preamles(ref eth_pkt_item pkt);
        pkt.insert_fcs();
        pkt.pkt_data={8'h55,8'h55,8'h55,8'h55,8'h55,8'h55,8'hd5,pkt.pkt_data};
        pkt.pkt_len+=7;
    endfunction


    task drive_pkt();
        bit[7:0]  txd[8];
        bit[7:0]  txc;
        bit[2:0]  lane;
        int       idx;
        lane=0;
        repeat(pre_idle)
        begin
            txd[lane]=XGMII_CTRL_IDLE;
            txc[lane]=1'b1;
            if(lane==7)
            begin
                @(posedge vif.clk);
                vif.txd={txd[7],txd[6],txd[5],txd[4],txd[3],txd[2],txd[1],txd[0]};
                vif.txc=txc;
            end
            lane++;
        end
        drv_st=XGMII_ST_IDLE;
        while(1)
        begin
            case(drv_st)
                XGMII_ST_IDLE:
                begin
                    txd[lane]=XGMII_CTRL_IDLE;
                    txc[lane]=1'b1;
                    if(lane==3 || lane==7)
                    begin
                        if(get_pkt())
                            drv_st=XGMII_ST_START;
                        else
                            drv_st=XGMII_ST_IDLE;
                    end
                    else
                        drv_st=XGMII_ST_IDLE;
                end
                XGMII_ST_START:
                begin
                    txd[lane]=XGMII_CTRL_START;
                    txc[lane]=1'b1;
                    drv_st=XGMII_ST_DATA;
                    idx=0;
                end
                XGMII_ST_DATA:
                begin
                    txd[lane]=tx_pkt.pkt_data[idx++];
                    txc[lane]=1'b0;
                    if(idx==tx_pkt.pkt_len)
                        drv_st=XGMII_ST_TERMINATE;
                    else
                        drv_st=XGMII_ST_DATA;
                end
                XGMII_ST_TERMINATE:
                begin
                    txd[lane]=XGMII_CTRL_TERMINATE;
                    txc[lane]=1'b1;
                    drv_st=XGMII_ST_GAP;
                    idx=0;
                    tx_pkt_cnt++;
                    $display("%s has sent %0d(start from 1) packets, channel=%0d @ %t",vif_name,tx_pkt_cnt,tx_pkt.channel,$realtime);
                end
                XGMII_ST_GAP:
                begin
                    txd[lane]=XGMII_CTRL_IDLE;
                    txc[lane]=1'b1;
                    if(tx_pkt.gap*8<12)//12 * ethernet-frame-idle
                        `uvm_fatal("XGMII_DRIVER",$sformatf("The packet gap=%0d, it must be greater than or equal 12 IDLE bytes",tx_pkt.gap))
                    if(idx<tx_pkt.gap*8)
                    begin
                        drv_st=XGMII_ST_GAP;
                        idx++;
                    end
                    else
                        drv_st=XGMII_ST_IDLE;
                end
            endcase
            if(lane==7)
            begin
                @(posedge vif.clk);
                #100ps;
                vif.txd={txd[7],txd[6],txd[5],txd[4],txd[3],txd[2],txd[1],txd[0]};
                vif.txc=txc;
            end
            lane++;
        end
    endtask

    function bit get_pkt();
        if(arp_pkt_q.size>0)
            tx_pkt=arp_pkt_q.pop_front();
        else if(tx_pkt_q.size>0)
            tx_pkt=tx_pkt_q.pop_front();
        else
            return 0;
        //tx_pkt.save_pkt($sformatf("%s_tx_pkt.txt",vif_name));
        tx_pkt.add_padding();//if pkt_len<60, need
        add_fcs_preamles(tx_pkt);
        return 1;
    endfunction

endclass
