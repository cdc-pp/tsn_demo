class eth10g_base_test extends uvm_test;

    `uvm_component_utils(eth10g_base_test)

    xdma_model    xdma_rm;

    xgmii_driver    mac0_drv;
    xgmii_monitor   mac0_mon;
    xgmii_driver    mac1_drv;
    xgmii_monitor   mac1_mon;

    string test_name;

    rand bit[47:0] local_mac[];
    rand bit[47:0] remote_mac[];
    rand bit[31:0] local_ip[];
    rand bit[31:0] remote_ip[];
    rand bit[15:0] local_port[];
    rand bit[15:0] remote_port[];
    rand bit[2:0]  local_pri[];
    rand bit[11:0] local_vid[];
    rand bit[2:0]  remote_pri[];
    rand bit[11:0] remote_vid[];

    int            cycle_gap;
    bit[31:0]      tas_gate_ctl_list[];
    real           tas_cycle_start_time;
    real           redund_max_delay;

    randc bit[15:0] randc_15b;

    constraint this_c{
            local_mac.size   ==2;
            // local_ip.size    ==APP_NUM;
            local_ip.size    ==PORT_NUM;
            local_port.size  ==TX_CHANNEL_NUM;
            remote_mac.size  ==PORT_NUM;
            remote_ip.size   ==PORT_NUM;
            remote_port.size ==RX_CHANNEL_NUM;
            local_pri.size   ==TX_CHANNEL_NUM;
            remote_pri.size  ==1;
            local_vid.size   ==1;
            remote_vid.size  ==1;
            foreach(local_pri[i]) local_pri[i]==3'h2;
            foreach(remote_mac[i]) remote_mac[i][47:40]==8'h02;
            foreach(local_mac[i])  local_mac[i][47:40] ==8'h08;
    }
    
    int chn_set=8;

    event rx_buf_wptr_updated;
    event tx_buf_rptr_updated;
    event tx_buf_wptr_reading;
    event reassem_flag_updated;
    int idle_slope;
    int send_slope;
    int hi_credits;
    int lo_credits;
    pkt_buffer  rx_pkt_buf_q[RX_CHANNEL_NUM][$];

    eth_pkt_item  tx_rm_pkt_q[TX_CHANNEL_NUM][$];
    pkt_buffer  rx_rm_pkt_buf_q[RX_CHANNEL_NUM][$];
    eth_pkt_item rx_pkt_q[$];
    bit[63:0] chn_bytes[TX_CHANNEL_NUM];
    bit[63:0] pri_bytes[8];
    real      pri_first_ts[8];
    real      pri_ts[8];
    int       last_pkt_len[TX_CHANNEL_NUM];
    int tx_chn_q[$];
    real tx_delay_q[$];
    real tx_chn_bandwidth_q[TX_CHANNEL_NUM][$];
    real tx_pri_bandwidth_q[8][$];
    real tx_chn_bandwidth[TX_CHANNEL_NUM];
    real bdwth_avg[TX_CHANNEL_NUM];
    real chn_ts0[TX_CHANNEL_NUM];
    real chn_sof_ts[TX_CHANNEL_NUM];
    real gptp_rtc_offset;
    bit[31:0]  tx_pkt_num=32'hffffffff;
    bit  is_last_packet;
    bit[31:0] tx_rate[TX_CHANNEL_NUM];
    real exp_rate[TX_CHANNEL_NUM];
    int update_rx_rptr_delay=1;
    real rx_pause[RX_CHANNEL_NUM];
    bit[12:0] hash_a[TX_CHANNEL_NUM];//hash_array
    bit[11:0] hash_redund[TX_CHANNEL_NUM];//hash_array
    bit[15:0] hash_redund_crc[TX_CHANNEL_NUM];//hash_array
    bit[95:0] tuple3_q[$];
    bit[15:0] exp_rtag_sn[TX_CHANNEL_NUM];
    bit[3:0]  output_port[TX_CHANNEL_NUM];
    bit[3:0]  input_port[RX_CHANNEL_NUM];
    bit[11:0] tx_vlan_id[TX_CHANNEL_NUM];
    int host_rx_pkt_cnt;
    eth_pkt_item save_for_redundent_pkt[TX_CHANNEL_NUM];
    bit first_redund_fr_rcvd[TX_CHANNEL_NUM];
    int chn_tx_pkt_cnt[TX_CHANNEL_NUM];

    virtual axi_lite_intf m_axil_vif;
    virtual lb_intf lb_vif;//缓存fifo接口
    
    // bit[66:0] rx_cb_comb[RX_CHANNEL_NUM];
    // bit[66:0] tx_cb_comb[TX_CHANNEL_NUM];
    bit[37:0] rx_cb_comb[RX_CHANNEL_NUM];
    bit[37:0] tx_cb_comb[TX_CHANNEL_NUM];	
    int       rx_cb_idx;
    int       tx_cb_idx;
/*     function int find_rx_cb_comb(bit[66:0] i_c);
        for(int i=0;i<rx_cb_idx;i++)
        begin
            // if(i_c==rx_cb_comb[i])
            if(i_c[31:0]==rx_cb_comb[i][31:0] && i_c[66:64]==rx_cb_comb[i][66:64])
            begin
                return i;
            end
        end
        return -1;
    endfunction 
	
    function void print_rx_cb_comb();
        $display("The total RX CB Redundent Lib items is %0d",rx_cb_idx);
        for(int i=0;i<rx_cb_idx;i++)
        begin
            $display("%4d: %3b, %8h, %8h",i,rx_cb_comb[i][66:64],rx_cb_comb[i][63:32],rx_cb_comb[i][31:0]);
        end
    endfunction	
	

    function int find_tx_cb_comb(bit[66:0] i_c);
        for(int i=0;i<tx_cb_idx;i++)
        begin
            if(i_c==tx_cb_comb[i])
            begin
                return i;
            end
        end
        return -1;
    endfunction

    function void print_tx_cb_comb();
        $display("The total TX CB Redundent Lib items is %0d",tx_cb_idx);
        for(int i=0;i<tx_cb_idx;i++)
        begin
            $display("%4d: %3b, %8h, %8h",i,tx_cb_comb[i][66:64],tx_cb_comb[i][63:32],tx_cb_comb[i][31:0]);
        end
    endfunction	
	

*/
    function int find_rx_cb_comb(bit[37:0] i_c);
        for(int i=0;i<rx_cb_idx;i++)
        begin
            // if(i_c==rx_cb_comb[i])
            if(i_c[37:0]==rx_cb_comb[i][37:0])
            begin
                return i;
            end
        end
        return -1;
    endfunction	

    function void print_rx_cb_comb();
        $display("The total RX CB Redundent Lib items is %0d",rx_cb_idx);
        for(int i=0;i<rx_cb_idx;i++)
        begin
            $display("%4d: %6b, %8h",i,rx_cb_comb[i][37:32],rx_cb_comb[i][31:0]);
        end
    endfunction

    function int find_tx_cb_comb(bit[37:0] i_c);
        for(int i=0;i<tx_cb_idx;i++)
        begin
            if(i_c==tx_cb_comb[i])
            begin
                return i;
            end
        end
        return -1;
    endfunction

    function void print_tx_cb_comb();
        $display("The total TX CB Redundent Lib items is %0d",tx_cb_idx);
        for(int i=0;i<tx_cb_idx;i++)
        begin
            $display("%4d: %6b, %8h",i,tx_cb_comb[i][37:32], tx_cb_comb[i][31:0]);
        end
    endfunction	

    function new(string name="",uvm_component parent=null);
        super.new(name,parent);
        for(int i=0;i<TX_CHANNEL_NUM;i++)
            save_for_redundent_pkt[i]=eth_pkt_item::type_id::create("save_for_redundent_pkt");
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        xdma_rm=xdma_model::type_id::create("xdma_rm",this);
        mac0_drv=xgmii_driver::type_id::create("mac0_drv",this);
        mac0_mon=xgmii_monitor::type_id::create("mac0_mon",this);
        mac0_drv.vif_name="xgmii_vif_0";
        mac0_mon.vif_name="xgmii_vif_0";
        mac1_drv=xgmii_driver::type_id::create("mac1_drv",this);
        mac1_mon=xgmii_monitor::type_id::create("mac1_mon",this);
        mac1_drv.vif_name="xgmii_vif_1";
        mac1_mon.vif_name="xgmii_vif_1";
        if(!uvm_config_db#(virtual axi_lite_intf)::get(this,"","m_axil_vif",m_axil_vif))
            `uvm_fatal("Get Interface","Get interface m_axil_vif Fail!")
    endfunction

    function void start_of_simulation_phase(uvm_phase phase);
        if(this.randomize()==0)
            `uvm_fatal(test_name,"Random Generation Fail")
        gen_port();
        
        if(detect_duplicate(remote_port)>0)
            `uvm_fatal(test_name,"Generate remote port fail")
        if(detect_duplicate(local_port)>0)
            `uvm_fatal(test_name,"Generate local port fail")
        foreach(remote_ip[i]) remote_ip[i][23:8]=~local_port[i];
			
        for(int pri=0;pri<PRI_NUM;pri++)
            for(int port=0;port<PORT_NUM;port++)
                for(int app=0;app<APP_NUM;app++)
                begin
                    int chn;
                    chn=pri*APP_NUM*PORT_NUM + port*APP_NUM + app;
                    local_pri[chn]=7-pri;
                end

		gen_redund_hashcfg();

		$display("-------gen_redund_hashcfg--------");
    endfunction

    function void gen_port();
        int chn,s,cnt,max;
        bit hash_bucket[8][1024];
        s=remote_port.size();
        for(chn=0;chn<s;chn++)
        begin
            void'(this.randomize(randc_15b));
            remote_port[chn]=randc_15b;
        end
        
        foreach(local_ip[i]) local_ip[i][23:8]=~remote_port[i];

        chn=0;
        s=local_port.size();
        while(chn<s)
        begin
            bit hit_goal;
            bit[10:0] idx;
            void'(this.randomize(randc_15b));
            local_port[chn]=randc_15b;
            // idx=hash_crc11_d48({local_ip[chn%APP_NUM],local_port[chn]},11'h7ff);
            idx=hash_crc11_d48({local_ip[chn%PORT_NUM],local_port[chn]},11'h7ff);
            idx[10]=1'b0;
            hit_goal=0;
            max=0;
            for(int k=0;k<8;k++)
            begin
                if(k>max)
                    max=k;
                if(hash_bucket[k][idx]==1'b0)
                begin
                    hash_bucket[k][idx]=1'b1;
                    hash_a[chn]={k[2:0],idx[9:0]};
                    hit_goal=1;
                    break;
                end
            end
            if(hit_goal==1)
                chn++;
            else
            begin
                cnt++;
                if(cnt>8191)
                begin
                    `uvm_fatal(test_name,$sformatf("Try %0d times, Generate Hash Fail",max))
                end
            end
        end
        $display("The Maximum Hash Bucket is %0d, Hash confilict %0d",max,cnt);
        for(int i=0;i<=max;i++)
        begin
            $display("Hash Bucket %0d:",i);
            for(int j=0;j<1024;j++)
            begin
                if(hash_bucket[i][j]==1'b1)
                begin
                    for(int k=0;k<1024;k++)
                        if(hash_a[k]=={i[2:0],j[9:0]})
                            $write("%4d ",k);
                end
                else
                    $write("---- ");
                if((j+1)%32==0)
                    $write("\n");
            end
        end
    endfunction

    function void gen_redund_hashcfg();
        int chn,s,cnt,max,dscp,sip_snt;
        bit hash_bucket[4][1024];
        chn=0;
        // s=remote_port.size();
        s=CB_CFG_NUM;
        while(chn<s)
        begin
            bit hit_goal;
            bit[9:0] idx;
			dscp	= 7 - (chn/PORT_NUM/APP_NUM)%PRI_NUM;
			sip_snt	= chn/APP_NUM%PORT_NUM;
            idx=hash_crc10_d48({10'b11_1111_1111,dscp[2:0],3'b0,remote_ip[sip_snt]},10'h3FF);
			hash_redund_crc[chn] = hash_crc16_d48({10'b11_1111_1111,dscp[2:0],3'b0,remote_ip[sip_snt]},16'hFFFF);
			// $display("The dscp[%0d] is %0h,remote_ip[%0d] %0h, idx  %h",chn,dscp,chn,remote_ip[sip_snt],idx);
			hit_goal=0;
            max=0;
            for(int k=0;k<4;k++)
            begin
                if(k>max)
                    max=k;
                if(hash_bucket[k][idx]==1'b0)
                begin
                    hash_bucket[k][idx]=1'b1;
                    hash_redund[chn]={k[1:0],idx[9:0]};
                    hit_goal=1;
                    break;
                end
            end
            if(hit_goal==1)
                chn++;
            else
            begin
                cnt++;
                if(cnt>4095)
                begin
                    `uvm_fatal(test_name,$sformatf("Try %0d times,CB Generate Hash Fail",max))
                end
            end
        end
        $display("The Maximum Hash Bucket is %0d,CB  Hash confilict %0d",max,cnt);
        for(int i=0;i<=max;i++)
        begin
            $display("Hash Bucket %0d:",i);
            for(int j=0;j<1024;j++)
            begin
                if(hash_bucket[i][j]==1'b1)
                begin
                    for(int k=0;k<1024;k++)
                        if(hash_redund[k]=={i[1:0],j[9:0]})
                            $write("%4d ",k);
                end
                else
                    $write("---- ");
                if((j+1)%32==0)
                    $write("\n");
            end
        end
    endfunction

    function void set_cbs(int i_s);
        idle_slope=i_s;//MBps
        send_slope=1250-idle_slope;
        lo_credits=192*send_slope;//95.125*send_slope
        hi_credits=2*lo_credits;
    endfunction

    function void array_print(bit[15:0] a[]);
        int s;
        s=a.size();
        for(int k=0;k<s;k++)
        begin
            $write("%4h ",a[k]);
            if((k+1)%32==0 || k==s-1)
                $write("\n");
        end
    endfunction

    function int detect_duplicate(bit[15:0] a[]);
        int s;
        s=a.size();
        for(int i=0;i<s-1;i++)
            for(int j=i+1;j<s;j++)
            begin
                if(a[i]==a[j])
                begin
                    $display("a[%0d]=a[%0d]=%4h",i,j,a[i]);
                    return j;
                end
            end
        return -1;
    endfunction

    function int get_all_rm_pkt_q_size();
        int item_num;
        foreach(tx_rm_pkt_q[i])
            item_num+=tx_rm_pkt_q[i].size();
        foreach(rx_rm_pkt_buf_q[i])
            item_num+=rx_rm_pkt_buf_q[i].size();
        return item_num;
    endfunction

    function int get_tx_rm_pkt_q_size();
        int item_num;
        foreach(tx_rm_pkt_q[i])
        begin
            if(tx_rm_pkt_q[i].size()>0)
                $display("There are %0d items in TX Reference Queue[%0d]",tx_rm_pkt_q[i].size(),i);
            item_num+=tx_rm_pkt_q[i].size();
        end
        return item_num;
    endfunction

    function int get_rx_rm_pkt_q_size();
        int item_num;
        foreach(rx_rm_pkt_buf_q[i])
        begin
            if(rx_rm_pkt_buf_q[i].size()>0)
                $display("There are %0d items in RX Reference Queue[%0d]",rx_rm_pkt_buf_q[i].size(),i);
            item_num+=rx_rm_pkt_buf_q[i].size();
        end
        return item_num;
    endfunction

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        init_env();
        cfg();
        fork
            get_rx_data();
            get_reassembly_data();
            tas_process();
            load_rx_rptr_page();
            get_2mac_pkt();
            rx_online_check();
            xdma_write_request_manager();
            xdma_read_request_manager();
        join_none
        #300us;
        main();
        phase.drop_objection(this);
    endtask

    task tas_process();
        int gcl_size,gap;
        gcl_size=tas_gate_ctl_list.size();
        if(gcl_size>0)
        begin
            $display("Now time=%t, tas_cycle_start_time=%f",$realtime,tas_cycle_start_time);
            while($realtime-gptp_rtc_offset<tas_cycle_start_time)
                #1ns;
            $display("TAS Cycle Time Start @ %t",$realtime);
            cycle_gap=cycle_gap/1000;
            while(1)
            begin
                for(int i=0;i<gcl_size;i++)
                begin
                    bit[2:0]  pri;
                    bit[7:0]  gate_state;
                    bit[23:0] timeinterval;
                    timeinterval=tas_gate_ctl_list[i][31:8];
                    gate_state=tas_gate_ctl_list[i][7:0];
                    repeat(8)
                    begin
                        if(gate_state[pri])
                        begin
                            real bandwidth,delta;
                            delta=pri_ts[pri]-pri_first_ts[pri];
                            if(delta>0 && pri_bytes[pri]>64'h0)
                            begin
                                bandwidth=1000*pri_bytes[pri]/delta;//MBps
                                //$display("Priority[%0d] Bandwidth=%f, @ %t",pri,bandwidth,$realtime);
                                $display("Priority[%0d] Bandwidth=%f MBps, Bytes=%0d, pri_ts=%f, pri_first_ts=%f, @ %t",pri,bandwidth,pri_bytes[pri],pri_ts[pri],pri_first_ts[pri],$realtime);
                                tx_pri_bandwidth_q[pri].push_back(bandwidth);
                            end
                            else
                                $display("Priority[%0d] Bandwidth Calculate Fail! Bytes=%0d, pri_ts=%f, pri_first_ts=%f, @ %t",pri,pri_bytes[pri],pri_ts[pri],pri_first_ts[pri],$realtime);
                            pri_bytes[pri]=64'h0;
                        end
                        pri++;
                    end
                    for(int chn=0;chn<TX_CHANNEL_NUM;chn++)
                    begin
                        pri=local_pri[chn];
                        if(gate_state[pri])
                            chn_sof_ts[chn]=0;
                    end
                    m_axil_vif.tas_timeinterval_pulse=1;
                    #10ns;
                    m_axil_vif.tas_timeinterval_pulse=0;
                    #990ns;
                    timeinterval=timeinterval/1000;
                    repeat(timeinterval-1) #1us;
                end
                repeat(cycle_gap) #1us;
            end
        end
    endtask

    virtual function void set_dma_size();
        for(int i=0;i<TX_CHANNEL_NUM;i++)
        begin
            tx_page_num[i]=16;
            exp_rate[i]=1;
        end
        for(int i=0;i<RX_CHANNEL_NUM;i++)
        begin
            rx_page_num[i]=16;
        end
        if(REASSEM_BLOCK_NUM%8!=0)
            `uvm_fatal(test_name,"Parameter REASSEM_BLOCK_NUM should be multiple of 8")
    endfunction

    function bit [63:0] get_addr(int idx);
        return page_valid_q[idx].address;
    endfunction

    function int search(input bit[63:0] addr, output bit match);
        int idx,min_idx,max_idx;
        bit [63:0] addr_in_q;
        min_idx=0;
        max_idx=page_valid_q.size;
        if(max_idx==0)
        begin
            match=0;
            return -1;//push_back
        end
        max_idx--;
        while(1)
        begin
            if(max_idx-min_idx<2)
            begin
                if(addr>get_addr(max_idx))
                begin
                    match=0;
                    return -1;//push_back
                end
                if(addr==get_addr(max_idx))
                begin
                    match=1;
                    return max_idx;
                end
                if(addr==get_addr(min_idx))
                begin
                    match=1;
                    return min_idx;
                end
                if(addr>get_addr(min_idx))
                begin
                    match=0;
                    return min_idx;
                end
                if(addr<get_addr(min_idx))
                begin
                    match=0;
                    return -2;//push_front
                end
            end
            idx=(min_idx + max_idx)/2;
            addr_in_q=get_addr(idx);
            if(addr==addr_in_q)
            begin
                match=1;
                return idx;
            end
            if(addr>addr_in_q)
                min_idx=idx;
            else
                max_idx=idx;
        end
    endfunction

    function bit buf_validation(page new_page);
        int idx;
        int len;
        bit match;
        bit[63:0] addr;
        addr=new_page.address;
        len=new_page.page_size;
        idx=search(addr,match);
        if(match)
            return 0;
        else
        begin
            if(idx==-1)
            begin
                int q_size;
                q_size=page_valid_q.size();
                if(q_size>0 && addr>=page_valid_q[q_size-1].address+page_valid_q[q_size-1].page_size || q_size==0)
                begin
                    page_valid_q.push_back(new_page);
                    return 1;
                end
                else
                    return 0;
            end
            else if(idx==-2)
            begin
                if(addr+len<page_valid_q[0].address)
                begin
                    page_valid_q.push_front(new_page);
                    return 1;
                end
                else
                    return 0;
            end
            else
            begin
                if(addr>=page_valid_q[idx].address+page_valid_q[idx].page_size && addr+len<page_valid_q[idx+1].address)
                begin
                    page_valid_q.insert(idx+1,new_page);
                    return 1;
                end
                else
                    return 0;
            end
        end
    endfunction

    function page search_page(bit[63:0] addr,int len);
        page target_page;
        int idx;
        bit match;
        idx=search(addr,match);
        if(match)
        begin
            if(len<=page_valid_q[idx].page_size)
            begin
                target_page=page_valid_q[idx];
                return target_page;
            end
        end
        else
        begin
            if(idx==-2)
                return target_page;
            if(idx==-1)
            begin
                int q_size;
                q_size=page_valid_q.size();
                if(addr+len<=page_valid_q[q_size-1].address+page_valid_q[q_size-1].page_size)
                begin
                    target_page=page_valid_q[q_size-1];
                    return target_page;
                end
            end
            else
            begin
                if(addr+len<=page_valid_q[idx].address+page_valid_q[idx].page_size)
                begin
                    target_page=page_valid_q[idx];
                    return target_page;
                end
            end
        end
        return target_page;
    endfunction

    function void set_page_address(page p);
        bit[63:0] a;
        int try_cnt,page_size_width;
        void'(std::randomize(a) with{a>p.page_size;});
        page_size_width=$clog2(p.page_size);
        if(page_size_width<4)
            page_size_width=4;
        for(int i=0;i<page_size_width;i++)
            a[i]=1'b0;
        p.address=a;
        while(buf_validation(p)==0)
        begin
            if(try_cnt>100)
                `uvm_fatal(test_name,"Generate Page Address Fail!")
            void'(std::randomize(a) with{a>p.page_size;});
            for(int i=0;i<page_size_width;i++)
                a[i]=1'b0;
            p.address=a;
            try_cnt++;
        end
    endfunction

    function void init_env();
        set_dma_size();
		// $display("1---rx_page_num[1] = %x\n", rx_page_num[1]);
        set_reverse_crc_table();
        for(int i=0;i<TX_CHANNEL_NUM;i++)
            void'(std::randomize(tx_vlan_id[i]));
        for(int i=0;i<TX_CHANNEL_NUM;i++)
        begin
            tx_pkt_dsc_page[i]=new(TX_PKT_DSC,64'h0,i,0,PKT_DSC_SIZE*tx_page_num[i]);
            tx_page[i]=new[tx_page_num[i]];
            for(int j=0;j<tx_page_num[i];j++)
                tx_page[i][j]=new(TX,64'h0,i,j);
        end
        for(int i=0;i<RX_CHANNEL_NUM;i++)
        begin
            rx_pa_list_page[i]=new(RX_PA_LIST,64'h0,i,0,8*rx_page_num[i]);
            rx_page[i]=new[rx_page_num[i]];
            for(int j=0;j<rx_page_num[i];j++)
                rx_page[i][j]=new(RX,64'h0,i,j);
        end

        tx_wptr_page=new(TX_WPTR,64'h0,0,0,4*TX_CHANNEL_NUM);
        tx_rptr_page=new(TX_RPTR,64'h0,0,0,4*TX_CHANNEL_NUM);
        rx_wptr_page=new(RX_WPTR,64'h0,0,0,4*RX_CHANNEL_NUM);
        rx_rptr_page=new(RX_RPTR,64'h0,0,0,4*RX_CHANNEL_NUM);

        for(int i=0;i<TX_CHANNEL_NUM;i++)
            for(int j=0;j<tx_page_num[i];j++)
                set_page_address(tx_page[i][j]);

        for(int i=0;i<RX_CHANNEL_NUM;i++)
            for(int j=0;j<rx_page_num[i];j++)
                set_page_address(rx_page[i][j]);

        for(int i=0;i<TX_CHANNEL_NUM;i++)
            set_page_address(tx_pkt_dsc_page[i]);

        for(int i=0;i<RX_CHANNEL_NUM;i++)
            set_page_address(rx_pa_list_page[i]);

        set_page_address(tx_wptr_page);
        set_page_address(rx_wptr_page);
        set_page_address(tx_rptr_page);
        set_page_address(rx_rptr_page);

        load_rx_pa_list_page();

        for(int i=0;i<REASSEM_BLOCK_NUM;i++)
        begin
            reassem_page[i]=new[REASSEM_PAGE_NUM];
            for(int j=0;j<REASSEM_PAGE_NUM;j++)
            begin
                reassem_page[i][j]=new(REASSEM,64'h0,i,j);
                set_page_address(reassem_page[i][j]);
            end
        end
        reassem_pa_list_page=new(REASSEM_PA_LIST,64'h0,0,0,8*REASSEM_PAGE_NUM*REASSEM_BLOCK_NUM);
        set_page_address(reassem_pa_list_page);
        reassem_flag_page=new(REASSEM_FLAG,64'h0,0,0);
        set_page_address(reassem_flag_page);

        for(int i=0;i<REASSEM_BLOCK_NUM;i++)
            load_reassem_pa_list_page(i);
       
    endfunction

    function void inject_pa_list_page(page pa_list_page,page update_page);
        bit[63:0] a;
        int       offset;
        a=update_page.address;
        if(update_page.p_d==REASSEM)
            offset=8*(REASSEM_PAGE_NUM*update_page.chn+update_page.idx);
        else
            offset=8*update_page.idx;
        for(int k=0;k<8;k++)
        begin
            pa_list_page.payload[offset+k]=a[7:0];
            a=a>>8;
        end
    endfunction

    function void load_rx_pa_list_page();
        for(int i=0;i<RX_CHANNEL_NUM;i++)
            for(int j=0;j<rx_page_num[i];j++)
                inject_pa_list_page(rx_pa_list_page[i],rx_page[i][j]);
    endfunction

    function void load_reassem_pa_list_page(int blk);
        //for(int i=0;i<REASSEM_BLOCK_NUM;i++)
            for(int j=0;j<REASSEM_PAGE_NUM;j++)
                inject_pa_list_page(reassem_pa_list_page,reassem_page[blk][j]);
    endfunction

    function void regen_page_address(page the_page);
        bit[63:0] a;
        int idx;
        bit match;
        int try_cnt;
        idx=search(the_page.address,match);
        if(match)
            page_valid_q.delete(idx);
        else
            `uvm_fatal(test_name,$sformatf("The Page Address=%h is not in page_valid_queue.",the_page.address))
        set_page_address(the_page);
    endfunction

    function void regen_reassem_page_address(int blk);
        //for(int i=0;i<REASSEM_BLOCK_NUM;i++)
            for(int j=0;j<REASSEM_PAGE_NUM;j++)
                regen_page_address(reassem_page[blk][j]);
    endfunction

    task dut_cfg();
        bit[31:0] reg_val;
        int chn_num;
		
		// $display("2---rx_page_num[1] = %x\n", rx_page_num[1]);
        if(TX_CHANNEL_NUM<RX_CHANNEL_NUM)
            chn_num=RX_CHANNEL_NUM;
        else
            chn_num=TX_CHANNEL_NUM;
        $display("DUT Config Begin @ %t",$realtime);
        @(posedge m_axil_vif.rst_n);
        gptp_rtc_offset=$realtime;
        m_axil_write(GLBL_TEST_REG,remote_ip[0]);
        m_axil_write(PRTL_TEST_REG,remote_ip[1]);
        m_axil_read(GLBL_TEST_REG,reg_val);
        if(reg_val!=~remote_ip[0])
            `uvm_error(test_name,$sformatf("Global Test Register Write and Read Error, Write Value=%h, but Read Value=%h",remote_ip[0],reg_val))
        m_axil_read(PRTL_TEST_REG,reg_val);
        if(reg_val!=~remote_ip[1])
            `uvm_error(test_name,$sformatf("Protocol Test Register Write and Read Error, Write Value=%h, but Read Value=%h",remote_ip[1],reg_val))
        
		// $display("3---rx_page_num[1] = %x\n", rx_page_num[1]);
		for(int i=0;i<chn_num;i++)
        begin
            if(i<TX_CHANNEL_NUM)
            begin
                m_axil_write(DMA_CFG_RX_PA_LIST_ADDR_REG,rx_pa_list_page[i].address[31:0]);
                m_axil_write(DMA_CFG_RX_PA_LIST_HADDR_REG,rx_pa_list_page[i].address[63:32]);
                m_axil_write(DMA_CFG_RX_BUF_NUM_REG,rx_page_num[i]);
				// $display("DMA_CFG_RX_BUF_NUM_REG[i] = %x\n",i,rx_page_num[i]);
                m_axil_write(DMA_CFG_RX_BUF_SIZE_REG,PAGE_SIZE);
                m_axil_write(DMA_CFG_TX_PKT_DSC_ADDR_REG,tx_pkt_dsc_page[i].address[31:0]);
                m_axil_write(DMA_CFG_TX_PKT_DSC_HADDR_REG,tx_pkt_dsc_page[i].address[63:32]);
                m_axil_write(DMA_CFG_TX_PKT_DSC_SIZE_REG,tx_page_num[i]);
                m_axil_write(DMA_CFG_CHN_REG,i);
            end
            else
                `uvm_fatal(test_name,"Configure Channel oversize!")
        end

        m_axil_write(DMA_CFG_FRE_PA_LIST_ADDR_REG,reassem_pa_list_page.address[31:0]);
        m_axil_write(DMA_CFG_FRE_PA_LIST_HADDR_REG,reassem_pa_list_page.address[63:32]);
        m_axil_write(DMA_CFG_FRE_FLAG_ADDR_REG,reassem_flag_page.address[31:0]);
        m_axil_write(DMA_CFG_FRE_FLAG_HADDR_REG,reassem_flag_page.address[63:32]);
        m_axil_write(DMA_CFG_FRE_BUF_SIZE_REG,REASSEM_PAGE_SIZE);
        m_axil_write(DMA_CFG_FRE_BUF_NUM_REG,REASSEM_PAGE_NUM);
        m_axil_write(DMA_CFG_FRE_BLK_NUM_REG,REASSEM_BLOCK_NUM);
        


        m_axil_write(DMA_TX_WPTR_ADDR_REG, tx_wptr_page.address[31:0]);
        m_axil_write(DMA_TX_WPTR_HADDR_REG,tx_wptr_page.address[63:32]);
        m_axil_write(DMA_TX_RPTR_ADDR_REG, tx_rptr_page.address[31:0]);
        m_axil_write(DMA_TX_RPTR_HADDR_REG,tx_rptr_page.address[63:32]);
        m_axil_write(DMA_RX_WPTR_ADDR_REG, rx_wptr_page.address[31:0]);
        m_axil_write(DMA_RX_WPTR_HADDR_REG,rx_wptr_page.address[63:32]);
        m_axil_write(DMA_RX_RPTR_ADDR_REG, rx_rptr_page.address[31:0]);
        m_axil_write(DMA_RX_RPTR_HADDR_REG,rx_rptr_page.address[63:32]);

        m_axil_write(PRTL_PORT0_MAC_LOW32_REG,local_mac[0][31:0]);
        m_axil_write(PRTL_PORT0_MAC_HIGH16_REG,{16'h0,local_mac[0][47:32]});
        m_axil_write(PRTL_PORT1_MAC_LOW32_REG,local_mac[1][31:0]);
        m_axil_write(PRTL_PORT1_MAC_HIGH16_REG,{16'h0,local_mac[1][47:32]});

        for(int i=0;i<chn_num;i++)
        begin
            bit[7:0] sel;
            sel=8'b0000_0001;
            if(hash_a[i][12:10]>0)
                repeat(hash_a[i][12:10]) sel=sel<<1;      
            //m_axil_write(PRTL_CFG_SIP_REG,local_ip[i%APP_NUM]);
            m_axil_write(PRTL_CFG_SIP_REG,local_ip[i%PORT_NUM]);
            m_axil_write(PRTL_CFG_SPORT_REG,{16'h0,local_port[i]});
            
            m_axil_write(PRTL_CFG_CHN_REG,i);
            m_axil_write(PRTL_CFG_HASH_CTL_REG,{8'h0,sel,6'h0,hash_a[i][9:0]});
        end

        for(int i=0;i<chn_num;i++)
        begin
			// if(exp_rate[i]!=0)
            //     tx_rate[i]=(2000.0/exp_rate[i])*4096;
            // else
            //     tx_rate[i]=32'h0;
			m_axil_write(PRTL_CFG_PRI_REG,{29'h0,local_pri[i]});
			m_axil_write(PRTL_CFG_RATE_REG,tx_rate[i]);
            m_axil_write(PRTL_CFG_REDT_PORT_REG,{28'h0,output_port[i]});
            m_axil_write(PRTL_CFG_REDT_CHN_REG,i);
        end

        m_axil_write(MAC_PORT0_MAC_LOW32_REG,local_mac[0][31:0]);
        m_axil_write(MAC_PORT0_MAC_HIGH16_REG,{16'h0,local_mac[0][47:32]});
        m_axil_write(MAC_PORT1_MAC_LOW32_REG,local_mac[1][31:0]);
        m_axil_write(MAC_PORT1_MAC_HIGH16_REG,{16'h0,local_mac[1][47:32]});

        for(int i=0;i<chn_num;i++)
        begin
            m_axil_write(MAC_CFG_VLANID_REG,{20'h0,tx_vlan_id[i]});
            m_axil_write(MAC_CFG_CHN_REG,i);
        end

        // for(int i=0;i<PORT_NUM;i++)
        // begin
            // m_axil_write(PRTL_CFG_DIP_REG,remote_ip[i]);
            // m_axil_write(PRTL_CFG_DMAC_LOW32_REG,remote_mac[i][31:0]);
            // m_axil_write(PRTL_CFG_DMAC_HIGH16_REG,{16'h0,remote_mac[i][47:32]});
            // m_axil_write(PRTL_CFG_ARPCHN_REG,i);
        // end

		m_axil_write(INDIV_RECOVERY_EN,{31'd0,1'b1});
		m_axil_write(VECTOR_RECOVERY_EN,{31'd0,1'b1});
		m_axil_write(MAC_CFG_REDUND_TIME_OUT_1G,32'd100);
		m_axil_write(MAC_CFG_REDUND_TIME_OUT_10G,32'd10);
		m_axil_write(MAC_CFG_REDUND_REV_WINDOW,RX_CB_WINDOW);
		m_axil_write(MAC_CFG_REDUND_OUTWINDOW_DISEN,{31'd0,1'b0});
		m_axil_write(LATENT_ERROR_EN,{31'd0,1'b0});
		m_axil_write(LATENT_ERROR_PERIOD,32'd40_000);
		m_axil_write(LATENT_ERROR_RESET_PERIOD,32'd4_000);
		m_axil_write(LATENT_ERROR_THRESH,32'd200);

        // for(int i=0;i<chn_num;i++)
        for(int i=0;i<CB_CFG_NUM;i++)
        begin
            bit[3:0] sel;
            sel=4'b0001;
            if(hash_redund[i][11:10]>0)
                repeat(hash_redund[i][11:10]) sel=sel<<1;
            m_axil_write(MAC_CFG_REDUND_STRM_ID,{hash_redund_crc[i][15:0],1'b1,i[14:0]});
            m_axil_write(MAC_CFG_REDUND_STRM_ID_HASH,{8'h0,sel,4'b0,6'b0,hash_redund[i][9:0]});
        end

        m_axil_write(TAS_CFG_DONE_REG,32'h0);
        m_axil_write(TAS_SLOT_NUM_REG,32'h0);
        m_axil_write(TAS_CFG_DONE_REG,32'h1);
    endtask

    task dut_cfg_check();
        bit[63:0] reg_val;
        int chn_num;
        if(TX_CHANNEL_NUM<RX_CHANNEL_NUM)
            chn_num=RX_CHANNEL_NUM;
        else
            chn_num=TX_CHANNEL_NUM;
        for(int i=0;i<chn_num;i++)
        begin
            m_axil_write(DMA_CFG_CHN_REG,i);
            if(i<TX_CHANNEL_NUM)
            begin
                m_axil_read(DMA_CFG_TX_PKT_DSC_ADDR_REG,reg_val[31:0]);
                m_axil_read(DMA_CFG_TX_PKT_DSC_HADDR_REG,reg_val[63:32]);
                if(tx_pkt_dsc_page[i].address!=reg_val)
                    `uvm_error(test_name,$sformatf("Read Channel[%0d] H2C PKT DSC Buffer Address Error! EXP=%h, but ACT=%h",i,tx_pkt_dsc_page[i].address,reg_val))
                m_axil_read(DMA_CFG_TX_PKT_DSC_SIZE_REG,reg_val[31:0]);
                if(tx_page_num[i]!=reg_val[31:0])
                    `uvm_error(test_name,$sformatf("Read Channel[%0d] H2C PKT DSC Number Error! EXP=%0d, but ACT=%0d",i,tx_page_num[i],reg_val[31:0]))
                m_axil_read(DMA_CFG_RX_PA_LIST_ADDR_REG,reg_val[31:0]);
                m_axil_read(DMA_CFG_RX_PA_LIST_HADDR_REG,reg_val[63:32]);
                if(rx_pa_list_page[i].address!=reg_val)
                    `uvm_error(test_name,$sformatf("Read Channel[%0d] C2H PA LIST Address Error! EXP=%h, but ACT=%h",i,rx_pa_list_page[i].address,reg_val))
                m_axil_read(DMA_CFG_RX_BUF_NUM_REG,reg_val[31:0]);
                if(rx_page_num[i]!=reg_val[31:0])
                    `uvm_error(test_name,$sformatf("Read Channel[%0d] C2H Buffer Number Error! EXP=%0d, but ACT=%0d",i,rx_page_num[i],reg_val[31:0]))
                m_axil_read(DMA_CFG_RX_BUF_SIZE_REG,reg_val[31:0]);
                if(PAGE_SIZE!=reg_val[31:0])
                    `uvm_error(test_name,$sformatf("Read Channel[%0d] C2H Buffer Size Error! EXP=%0d, but ACT=%0d",i,PAGE_SIZE,reg_val[31:0]))
            end
        end
        m_axil_read(DMA_TX_WPTR_ADDR_REG, reg_val[31:0]);
        m_axil_read(DMA_TX_WPTR_HADDR_REG,reg_val[63:32]);
        if(tx_wptr_page.address!=reg_val)
            `uvm_error(test_name,$sformatf("Read the Buffer Address for TX Buffer Write Pointers Error! EXP=%h, but ACT=%h",tx_wptr_page.address,reg_val))
        m_axil_read(DMA_RX_WPTR_ADDR_REG, reg_val[31:0]);
        m_axil_read(DMA_RX_WPTR_HADDR_REG,reg_val[63:32]);
        if(rx_wptr_page.address!=reg_val)
            `uvm_error(test_name,$sformatf("Read the Buffer Address for RX Buffer Write Pointers Error! EXP=%h, but ACT=%h",rx_wptr_page.address,reg_val))
        m_axil_read(DMA_TX_RPTR_ADDR_REG, reg_val[31:0]);
        m_axil_read(DMA_TX_RPTR_HADDR_REG,reg_val[63:32]);
        if(tx_rptr_page.address!=reg_val)
            `uvm_error(test_name,$sformatf("Read the Buffer Address for TX Buffer Read Pointers Error! EXP=%h, but ACT=%h",tx_rptr_page.address,reg_val))
        m_axil_read(DMA_RX_RPTR_ADDR_REG, reg_val[31:0]);
        m_axil_read(DMA_RX_RPTR_HADDR_REG,reg_val[63:32]);
        if(rx_rptr_page.address!=reg_val)
            `uvm_error(test_name,$sformatf("Read the Buffer Address for RX Buffer Read Pointers Error! EXP=%h, but ACT=%h",rx_rptr_page.address,reg_val))

        m_axil_read(PRTL_PORT0_MAC_LOW32_REG,reg_val[31:0]);
        m_axil_read(PRTL_PORT0_MAC_HIGH16_REG,reg_val[63:32]);
        if(local_mac[0]!=reg_val[47:0])
            `uvm_error(test_name,$sformatf("Read Port0 MAC Error! EXP=%h, but ACT=%h",local_mac[0],reg_val[47:0]))
        m_axil_read(PRTL_PORT1_MAC_LOW32_REG,reg_val[31:0]);
        m_axil_read(PRTL_PORT1_MAC_HIGH16_REG,reg_val[63:32]);
        if(local_mac[1]!=reg_val[47:0])
            `uvm_error(test_name,$sformatf("Read Port1 MAC Error! EXP=%h, but ACT=%h",local_mac[1],reg_val[47:0]))

        for(int i=0;i<chn_num;i++)
        begin
            bit[7:0] sel;
            sel=8'b0000_0001;
            if(hash_a[i][12:10]>0)
                repeat(hash_a[i][12:10]) sel=sel<<1;
            m_axil_write(PRTL_CFG_HASH_CTL_REG,{8'h0,sel,6'h0,hash_a[i][9:0]});
            m_axil_read(PRTL_CFG_CHN_REG,reg_val[31:0]);
            if(i[9:0] != reg_val[9:0])
	            `uvm_error(test_name,$sformatf("Read Channel[%0d] Error! EXP=%0d, but ACT=%0d",i,i,reg_val[9:0]))
            m_axil_read(PRTL_CFG_PRI_REG,reg_val[31:0]);
            if(local_pri[i] != reg_val[2:0])
	            `uvm_error(test_name,$sformatf("Read Channel[%0d] local priority Error! EXP=%h, but ACT=%h",i,local_pri[i],reg_val[2:0]))
            m_axil_read(PRTL_CFG_SIP_REG,reg_val[31:0]);
            // if(local_ip[i%APP_NUM]!=reg_val[31:0])
            if(local_ip[i%PORT_NUM]!=reg_val[31:0])
                `uvm_error(test_name,$sformatf("Read Channel[%0d] Source IP Error! EXP=%h, but ACT=%h",i,local_ip[i%APP_NUM],reg_val[31:0]))
            m_axil_read(PRTL_CFG_SPORT_REG,reg_val[31:0]);
            if(local_port[i]!=reg_val[15:0])
                `uvm_error(test_name,$sformatf("Read Channel[%0d] Source Port Error! EXP=%h, but ACT=%h",i,local_port[i],reg_val[15:0]))
            m_axil_read(PRTL_CFG_RATE_REG,reg_val[31:0]);
            if(tx_rate[i]!=reg_val[31:0])
                `uvm_error(test_name,$sformatf("Read Channel[%0d] TX Rate Error! EXP=%h, but ACT=%h",i,tx_rate[i],reg_val[31:0]))
        end
        for(int i=0;i<PORT_NUM;i++)
        begin
            m_axil_write(PRTL_CFG_ARPCHN_REG,i);
            m_axil_read(PRTL_CFG_DMAC_LOW32_REG,reg_val[31:0]);
            m_axil_read(PRTL_CFG_DMAC_HIGH16_REG,reg_val[63:32]);
            if(remote_mac[i]!=reg_val[47:0])
                `uvm_error(test_name,$sformatf("Read ARP-Bound[%0d] Destination MAC Error! EXP=%h, but ACT=%h",i,remote_mac[i],reg_val[47:0]))
            m_axil_read(PRTL_CFG_DIP_REG,reg_val[31:0]);
            if(remote_ip[i]!=reg_val[31:0])
                `uvm_error(test_name,$sformatf("Read ARP-Bound[%0d] Destination IP Error! EXP=%h, but ACT=%h",i,remote_ip[i],reg_val[31:0]))
        end

    endtask


    virtual task cfg();
        dut_cfg();
    endtask

    virtual task main();

    endtask

    function void report_phase(uvm_phase phase);
        uvm_report_server rpt_svr;
        int err_cnt;
        rpt_svr=get_report_server();
        err_cnt=rpt_svr.get_severity_count(UVM_ERROR);
        if(err_cnt==0)
            $display("\n%s End of Test: PASS",test_name);
        else
            $display("\n%s End of Test: FAIL",test_name);
    endfunction

    task m_axil_write(bit[31:0] addr,bit[31:0] wdata);
        int wait_cnt;
        @(posedge m_axil_vif.clk);
        while(!m_axil_vif.awready)
        begin
            if(wait_cnt>200)
                `uvm_fatal(test_name,"AXI Lite AW-Ready time out!")
            @(posedge m_axil_vif.clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.awaddr=addr;
        m_axil_vif.awvalid=1;
        @(posedge m_axil_vif.clk);
        #1ps;
        m_axil_vif.awaddr=0;
        m_axil_vif.awvalid=0;
        m_axil_vif.wvalid=1;
        m_axil_vif.wdata=wdata;
        m_axil_vif.wstrb=4'hf;
        @(posedge m_axil_vif.clk);
        wait_cnt=0;
        while(!m_axil_vif.wready)
        begin
            if(wait_cnt>200)
                `uvm_fatal(test_name,"AXI Lite W-Ready time out!")
            @(posedge m_axil_vif.clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.bready=1;
        m_axil_vif.wvalid=0;
        m_axil_vif.wdata=0;
        m_axil_vif.wstrb=4'h0;
        @(posedge m_axil_vif.clk);
        wait_cnt=0;
        while(!m_axil_vif.bvalid)
        begin
            if(wait_cnt>200)
                `uvm_fatal(test_name,"AXI Lite B-Valid time out!")
            @(posedge m_axil_vif.clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.bready=0;
        @(posedge m_axil_vif.clk);
    endtask

    task m_axil_read(input bit[31:0] addr,output logic [31:0] rdata);
        int wait_cnt;
        @(posedge m_axil_vif.clk);
        while(!m_axil_vif.arready)
        begin
            if(wait_cnt>200)
                `uvm_fatal(test_name,"AXI Lite AR-Ready time out!")
            @(posedge m_axil_vif.clk);
            wait_cnt++;
        end
        #1ps;
        m_axil_vif.araddr=addr;
        m_axil_vif.arvalid=1;
        @(posedge m_axil_vif.clk);
        #1ps;
        m_axil_vif.araddr=0;
        m_axil_vif.arvalid=0;
        m_axil_vif.rready=1;
        @(posedge m_axil_vif.clk);
        wait_cnt=0;
        while(!m_axil_vif.rvalid)
        begin
            if(wait_cnt>200)
                `uvm_fatal(test_name,"AXI Lite R-Valid time out!")
            @(posedge m_axil_vif.clk);
            wait_cnt++;
        end
        if(m_axil_vif.rresp!=0)
        begin
            rdata=32'hdead_c0de;
            `uvm_error(test_name,"AXI Lite Read Fail")
        end
        else
            rdata=m_axil_vif.rdata;
        #1ps;
        m_axil_vif.rready=0;
    endtask

    function void dma_ptr_print();
        for(int i=0;i<TX_CHANNEL_NUM;i++)
            $display("TX Channel[%0d]: Buf-Num=%0d, Write-Pointer=%0d, Read-Pointer=%0d",i,tx_page_num[i],tx_buf_wptr[i],tx_buf_rptr[i]);
        for(int i=0;i<RX_CHANNEL_NUM;i++)
            $display("RX Channel[%0d]: Buf-Num=%0d, Buf-Size=%0d, Write-Pointer=%0d-%0d, Read-Pointer=%0d-%0d",i,rx_page_num[i],PAGE_SIZE,rx_buf_wptr[i].idx,rx_buf_wptr[i].offset,rx_buf_rptr[i].idx,rx_buf_rptr[i].offset);
    endfunction

    task xdma_write_request_manager();
        int buf_idx;
        while(1)
        begin
            xdma_transaction xdma_tr;
            page wr_page;
            wait(xdma_rm.dma_write_trans_q.size>0);
            xdma_tr=xdma_rm.dma_write_trans_q.pop_front();
            wr_page=search_page(xdma_tr.address,xdma_tr.len);
			// $display("wr_page=%0d",wr_page);
            if(wr_page!=null)
            begin
                wr_page.print($sformatf("DUT DMA Writing(Address=0x%h, length=%0d) Hits",xdma_tr.address,xdma_tr.len));
                case(wr_page.p_d)
                    RX:
                    begin
                        int offset;
                        buf_ptr rx_rptr;
                        bit[31:0] dword;

                        offset=xdma_tr.address-wr_page.address;
                        dword[7:0]   = rx_rptr_page.payload[4*wr_page.chn+0];
                        dword[15:8]  = rx_rptr_page.payload[4*wr_page.chn+1];
                        dword[23:16] = rx_rptr_page.payload[4*wr_page.chn+2];
                        dword[31:24] = rx_rptr_page.payload[4*wr_page.chn+3];
                        rx_rptr.idx=dword*16/PAGE_SIZE;
                        rx_rptr.offset=((dword*16)%PAGE_SIZE)/16;
                        if(rx_rptr!=rx_buf_wptr[wr_page.chn] && rx_rptr.idx==wr_page.idx && rx_rptr.offset>=offset && rx_rptr.offset<offset+xdma_tr.len)
                            `uvm_error(test_name,$sformatf("RX Page Writing offset=%0d, Length=%0d. But Rx_Rptr_Idx=%0d, Rx_Rptr_Offset=%0d, overwrite! ",offset,xdma_tr.len,rx_rptr.idx,rx_rptr.offset))
                        for(int i=0;i<xdma_tr.len;i++)
                        begin
                            wr_page.payload[offset+i]=xdma_tr.data[i];
                        end
                    end
                    RX_WPTR:
                    begin
                        bit[31:0] w,i;
                        if(xdma_tr.len!=RX_CHANNEL_NUM*4)
                            `uvm_error(test_name,$sformatf("DUT updates rx-buf-wptr, but DMA Length=%0d, Error!",xdma_tr.len))
                        if(xdma_tr.address!=wr_page.address)
                            `uvm_error(test_name,$sformatf("DUT updates rx-buf-wptr, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,wr_page.address))
                        for(i=0;i<xdma_tr.len;i++)
                        begin
                            wr_page.payload[i]=xdma_tr.data[i];
                        end
                        i=0;
                        for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
                        begin
                            int idx,offset;
                            w={xdma_tr.data[i+3],xdma_tr.data[i+2],xdma_tr.data[i+1],xdma_tr.data[i]};
                            i+=4;
                            idx=w*16/PAGE_SIZE;
                            offset=w%(PAGE_SIZE/16);
                            if(idx<rx_page_num[chn])
                            begin
                                int used_bytes;
                                if(rx_buf_wptr[chn].idx!=idx || rx_buf_wptr[chn].offset!=offset)
                                    $display("DUT Update Channel[%0d] RX Write Pointer: rx-wptr=%0d, the Page_Index=%0d, Page_Offset=%0d",chn,w,idx,offset);
                                used_bytes=get_rx_used_bytes(chn);
                                rx_buf_wptr[chn].idx=idx;
                                rx_buf_wptr[chn].offset=offset;
                                if(used_bytes>get_rx_used_bytes(chn))
                                `uvm_error(test_name,$sformatf("Channel[%0d] DUT Write RX Page Ring overflow! tx-wptr=%0d.%0d, tx-rptr=%0d.%0d",chn,idx,offset,rx_buf_rptr[chn].idx,rx_buf_rptr[chn].offset))

                            end
                            else
                                `uvm_error(test_name,$sformatf("DUT Update Channel[%0d] RX Write Pointer=%0d, Page Index=%0d, Error! It exceeds the MAX Page Number(%0d)",chn,w,idx,rx_page_num[chn]))
                        end
                        ->rx_buf_wptr_updated;
                    end
                    TX_RPTR:
                    begin
                        bit[31:0] w,i;
                        if(xdma_tr.len!=TX_CHANNEL_NUM*4)
                            `uvm_error(test_name,$sformatf("DUT updates tx-buf-rptr, but DMA Length=%0d, Error!",xdma_tr.len))
                        if(xdma_tr.address!=wr_page.address)
                            `uvm_error(test_name,$sformatf("DUT updates tx-buf-rptr, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,wr_page.address))
                        for(i=0;i<xdma_tr.len;i++)
                        begin
                            wr_page.payload[i]=xdma_tr.data[i];
                        end
                        i=0;
                        for(int chn=0;chn<TX_CHANNEL_NUM;chn++)
                        begin
                            w={xdma_tr.data[i+3],xdma_tr.data[i+2],xdma_tr.data[i+1],xdma_tr.data[i]};
                            i+=4;
                            if(w<tx_page_num[chn])
                            begin
                                bit rptr_updated;
                                int last_used_page_num;
                                if(tx_buf_rptr[chn]!=w)
                                begin
                                    rptr_updated=1;
                                    $write("DUT Update Channel[%0d] TX Read Pointer: tx-rptr=%0d",chn,w);
                                end
                                last_used_page_num=get_tx_used_page_num(chn);
                                tx_buf_rptr[chn]=w;
                                if(rptr_updated==1)
                                    $write(", there are %0d packets to be sent.\n",get_tx_used_page_num(chn));
                                if(get_tx_used_page_num(chn)>last_used_page_num)
                                    `uvm_error(test_name,$sformatf("Channel[%0d] DUT Read TX Page Ring underflow! tx-wptr=%0d, tx-rptr=%0d",chn,tx_buf_wptr[chn],tx_buf_rptr[chn]))
                            end
                            else
                                `uvm_error(test_name,$sformatf("Dut Update Channel[%0d] tx-pkt-dsc-page pointer=%0d, but the tx_page_num=%0d",chn,w,tx_page_num[chn]))
                        end
                        ->tx_buf_rptr_updated;
                    end
                    REASSEM:
                    begin
                        int i,offset;
                        offset=xdma_tr.address-wr_page.address;
                        if(offset+xdma_tr.len>wr_page.page_size)
                            `uvm_error(test_name,$sformatf("DUT DMA Write Reassembly Page overflow, write length=%0d",xdma_tr.len))
                        for(i=0;i<xdma_tr.len;i++)
                            wr_page.payload[i]=xdma_tr.data[i];
                    end
                    REASSEM_FLAG:
                    begin
                        if(xdma_tr.len!=REASSEM_FLAG_PAGE_SIZE)
                            `uvm_error(test_name,$sformatf("DUT write reassembly flag page, but DMA Length=%0d, EXP Length=%0d",xdma_tr.len,REASSEM_FLAG_PAGE_SIZE))
                        if(xdma_tr.address!=wr_page.address)
                            `uvm_error(test_name,$sformatf("DUT write reassembly flag page, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,wr_page.address))
                        for(int i=0;i<xdma_tr.len;i++)
                            wr_page.payload[i]=xdma_tr.data[i];
                        ->reassem_flag_updated;
                    end
                endcase
            end
            else
                `uvm_error(test_name,$sformatf("DUT DMA Writing Operation with invalid address(0x%h) or length(%0d)",xdma_tr.address,xdma_tr.len))
        end
    endtask

    task load_rx_rptr_page();
        while(1)
        begin
            repeat(update_rx_rptr_delay)
                #1us;
            for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
            begin
                bit[31:0] dword;
                if(rx_pause[chn]>$realtime)
                    continue;
                dword=rx_buf_rptr[chn].idx*PAGE_SIZE/16+rx_buf_rptr[chn].offset;
                rx_rptr_page.payload[4*chn+0]=dword[7:0];
                rx_rptr_page.payload[4*chn+1]=dword[15:8];
                rx_rptr_page.payload[4*chn+2]=dword[23:16];
                rx_rptr_page.payload[4*chn+3]=dword[31:24];
            end
        end
    endtask

    task xdma_read_request_manager();
        int buf_idx;
        while(1)
        begin
            page rd_page;
            xdma_transaction xdma_tr;
            wait(xdma_rm.dma_read_req_trans_q.size>0);
            xdma_tr=xdma_rm.dma_read_req_trans_q.pop_front();
            rd_page=search_page(xdma_tr.address,xdma_tr.len);
            if(rd_page!=null)
            begin
                // rd_page.print($sformatf("DUT DMA Reading(Address=0x%h, length=%0d) Hits",xdma_tr.address,xdma_tr.len));
                case(rd_page.p_d)
                    TX:
                    begin
                        int offset,len,chn;
                        //bit[7:0] bytes_q[$];
                        len=xdma_tr.len;
                        offset=xdma_tr.address-rd_page.address;
                        if(offset+len>rd_page.page_size)
                            `uvm_error(test_name,$sformatf("DUT DMA Read TX Page overflow, Read address=%h,length=%0d, offset+length>page size",xdma_tr.address,xdma_tr.len))
                        else
                        begin
                            //offset=offset/16;
                            //chn=rd_page.chn;
                            //rd_page.unload_page(offset,len,bytes_q);
                            for(int i=0;i<xdma_tr.len;i++)
                            begin
                                xdma_tr.data[i]=rd_page.payload[offset+i];//bytes_q.pop_front();
                                //$write("%2h ",xdma_tr.data[i]);
                            end
                            //$display("\nread %0d bytes",xdma_tr.len);
                        end
                    end
                    TX_WPTR:
                    begin
                        bit[31:0] w,i;
                        if(xdma_tr.len!=TX_CHANNEL_NUM*4)
                            `uvm_error(test_name,$sformatf("DUT Reads tx-buf-wptr, but DMA Length=%0d, Error!",xdma_tr.len))
                        if(xdma_tr.address!=rd_page.address)
                            `uvm_error(test_name,$sformatf("DUT Reads tx-buf-wptr, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,rd_page.address))
                        ->tx_buf_wptr_reading;
                        #1ns;
                        for(int chn=0;chn<TX_CHANNEL_NUM;chn++)
                        begin
                            w=tx_buf_wptr[chn];
                            {xdma_tr.data[i+3],xdma_tr.data[i+2],xdma_tr.data[i+1],xdma_tr.data[i]}=w;
                            i+=4;
                            //$write("%2d ",w);
                            //if((chn+1)%32==0)
                            //    $write("\n");
                        end
                    end
                    RX_RPTR:
                    begin
                        bit[31:0] w,i;
                        if(xdma_tr.len!=RX_CHANNEL_NUM*4)
                            `uvm_error(test_name,$sformatf("DUT Reads rx-buf-rptr, but DMA Length=%0d, Error!",xdma_tr.len))
                        if(xdma_tr.address!=rd_page.address)
                            `uvm_error(test_name,$sformatf("DUT Reads rx-buf-rptr, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,rd_page.address))
                        for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
                        begin
                            xdma_tr.data[i+3]=rd_page.payload[i+3];
                            xdma_tr.data[i+2]=rd_page.payload[i+2];
                            xdma_tr.data[i+1]=rd_page.payload[i+1];
                            xdma_tr.data[i+0]=rd_page.payload[i+0];
                            w={xdma_tr.data[i+3],xdma_tr.data[i+2],xdma_tr.data[i+1],xdma_tr.data[i]};
                            //$write("%5d ",w);
                            //if((chn+1)%32==0)
                            //    $write("\n");

                            i+=4;
                        end
                    end
                    TX_PKT_DSC:
                    begin
                        int offset,len,chn;
                        bit[7:0] bytes_q[$];
                        chn=rd_page.chn;
                        len=xdma_tr.len;
                        offset=xdma_tr.address-rd_page.address;
                        if(xdma_tr.address[4:0]!=5'h0)
                            `uvm_error(test_name,$sformatf("DUT Reads tx-ptr-dsc, but DMA Address[4:0]=%h, is not 5'h0",xdma_tr.address[4:0]))
                        if(len%32!=0)
                            `uvm_error(test_name,$sformatf("DUT Reads tx-ptr-dsc, but read length=%0d, is not multiple of 32",len))
                        $display("DUT Read TX Packet Descriptors, from %0d to %0d,  Channel=%0d, @ %t",offset/32, offset/32+len/32-1,chn,$realtime);
                        offset=offset/16;
                        rd_page.unload_page(offset,len,bytes_q);
                        for(int i=0;i<xdma_tr.len;i++)
                        begin
                            xdma_tr.data[i]=bytes_q.pop_front();
                            //$write("%2h ",xdma_tr.data[i]);
                            //if((i+1)%32==0)
                            //    $write("\n");
                        end
                    end
                    TX_PA_LIST:
                    begin
                        int offset,len,chn;
                        bit[7:0] bytes_q[$];
                        chn=rd_page.chn;
                        if(xdma_tr.address[2:0]!=3'h0)
                            `uvm_error(test_name,$sformatf("DUT Reads TX PA List, but DMA Address[2:0]=%h, is not 3'h0",xdma_tr.address))
                        offset=xdma_tr.address-rd_page.address;
                        len=xdma_tr.len;
                        offset=offset/16;
                        rd_page.unload_page(offset,len,bytes_q);
                        for(int i=0;i<xdma_tr.len;i++)
                        begin
                            xdma_tr.data[i]=bytes_q.pop_front();
                        end
                    end
                    RX_PA_LIST:
                    begin
                        int offset,len,chn;
                        bit[7:0] bytes_q[$];
                        chn=rd_page.chn;
                        if(xdma_tr.address[2:0]!=3'h0)
                            `uvm_error(test_name,$sformatf("DUT Reads RX PA List, but DMA Address[2:0]=%h, is not 3'h0",xdma_tr.address))
                        offset=xdma_tr.address-rd_page.address;
                        offset=offset/16;
                        len=xdma_tr.len;
                        rd_page.unload_page(offset,len,bytes_q);
                        for(int i=0;i<xdma_tr.len;i++)
                        begin
                            xdma_tr.data[i]=bytes_q.pop_front();
                            //$write("%2h ",xdma_tr.data[i]);
                            //if((i+1)%32==0)
                            //    $write("\n");
                        end
                    end
                    REASSEM_PA_LIST:
                    begin
                        int offset;
                        if(xdma_tr.address[2:0]!=3'h0)
                            `uvm_error(test_name,$sformatf("DUT Reads REASSEM PA List, but DMA Address[2:0]=%h, is not 3'h0",xdma_tr.address))
                        offset=xdma_tr.address-rd_page.address;
                        for(int i=0;i<xdma_tr.len;i++)
                            xdma_tr.data[i]=rd_page.payload[offset+i];
                    end
                    REASSEM_FLAG:
                    begin
                        int offset,len,chn;
                        bit[7:0] bytes_q[$];
                        if(xdma_tr.len!=REASSEM_FLAG_PAGE_SIZE)
                            `uvm_error(test_name,$sformatf("DUT Reads Reassembly Flag, but DMA Length=%0d, Error!",xdma_tr.len))
                        if(xdma_tr.address!=rd_page.address)
                            `uvm_error(test_name,$sformatf("DUT Reads Reassembly Flag, but DMA Address=%h, is not the page start address(%h)",xdma_tr.address,rd_page.address))
                        offset=0;
                        len=xdma_tr.len;
                        rd_page.unload_page(offset,len,bytes_q);
                        for(int i=0;i<xdma_tr.len;i++)
                            xdma_tr.data[i]=bytes_q.pop_front();
                    end
                endcase
            end
            else
                `uvm_error(test_name,$sformatf("DUT DMA Reading Operation with invalid address(0x%h) or length(%0d)",xdma_tr.address,xdma_tr.len))
            xdma_rm.dma_read_rsp_trans_q.push_back(xdma_tr);//The xdma_tr.data maybe invalid, but send back to DUT anyway.
        end
    endtask

    task get_rx_data();
        while(1)
        begin
            @rx_buf_wptr_updated;
            for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
            begin
                int len;
                len=get_data_len(chn,rx_buf_rptr[chn],rx_buf_wptr[chn]);	// 获取当前接收buf�?数据的总长�?(字节为单�?)
                if(len>0)
                begin
                    unload_rx_buf(chn,rx_buf_rptr[chn],len);	// 从DMA 通道接收缓存�?提取数据，并组合成pkt_buffer报文(DMA 接收�?)，并将�?�报文写�? rx_pkt_buf_q
                    rx_buf_rptr[chn]=rx_buf_wptr[chn];			// 鏇存柊璇绘寚閽?
                end
            end
        end
    endtask

    task get_reassembly_data();
        while(1)
        begin
            @reassem_flag_updated;
            begin
                int len,offset;
                bit[7:0] byte_q[$];
                bit[REASSEM_BLOCK_NUM-1:0] flag;
                len=REASSEM_BLOCK_NUM/8;//byte
                offset=0;
                reassem_flag_page.unload_page(offset,len,byte_q);
                for(int i=0;i<REASSEM_BLOCK_NUM/8;i++)
                begin
                    flag=flag<<8;
                    flag[7:0]=byte_q.pop_front();
                end
                if(|flag==0)
                    `uvm_error(test_name,"DUT update Reassembly Flag with all zeros")
                for(int i=0;i<REASSEM_BLOCK_NUM;i++)
                begin
                    if(flag[i])
                    begin
                        unload_reassem_buf(i);
                        //regen_reassem_page_address(i);
                        //load_reassem_pa_list_page(i);
                    end
                end
            end
        end
    endtask

    function bit tx_pkt_compare(eth_pkt_item rm_pkt,eth_pkt_item rx_pkt);
        bit compare_ok;
        int chn;
        chn=rm_pkt.channel;
        compare_ok=1;

        if(rx_pkt.vlan_on!=rm_pkt.vlan_on)
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] VLAN Error! EXP vlan-on=%b, but ACT vlan-on=%b",chn,rm_pkt.vlan_on,rx_pkt.vlan_on))
            compare_ok=0;
            return 0;
        end
        else
        begin
            if(rx_pkt.vlan_on==1)
            begin
                if(rx_pkt.vlan_pri!=rm_pkt.vlan_pri)
                begin
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] VLAN Priority Error! EXP=%3b, but ACT=%3b",chn,rm_pkt.vlan_pri,rx_pkt.vlan_pri))
                    compare_ok=0;
                    return 0;
                end
                if(rx_pkt.vlan_id!=rm_pkt.vlan_id)
                begin
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] TX Channel[%0d] VLAN ID Error! EXP=0x%3h, but ACT=0x%3h",chn,rx_pkt.channel,rm_pkt.vlan_id,rx_pkt.vlan_id))
                    compare_ok=0;
                    return 0;
                end
            end
        end
        if(rx_pkt.dst_mac!=rm_pkt.dst_mac)
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] DMAC Error! EXP=%12h, but ACT=%12h",chn,rm_pkt.dst_mac,rx_pkt.dst_mac))
            compare_ok=0;
            return 0;
        end
        if(rx_pkt.src_mac[47:18]!=rm_pkt.src_mac[47:18] || rx_pkt.src_mac[15:0]!=rm_pkt.src_mac[15:0])
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] SMAC Error! EXP=%12h, but ACT=%12h",chn,rm_pkt.src_mac,rx_pkt.src_mac))
            compare_ok=0;
            return 0;
        end		
        if(rx_pkt.ipv4_dscp[5:3]!=rm_pkt.ipv4_dscp[5:3])
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] IPv4-TOS Error! EXP=%3b, but ACT=%3b",chn,rm_pkt.ipv4_dscp[5:3],rx_pkt.ipv4_dscp[5:3]))
            compare_ok=0;
            return 0;
        end
        if(rx_pkt.ipv4_dst_ip!=rm_pkt.ipv4_dst_ip)
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] IPv4-Dst-IP Error! EXP=0x%8h, but ACT=0x%8h",chn,rm_pkt.ipv4_dst_ip,rx_pkt.ipv4_dst_ip))
            compare_ok=0;
            return 0;
        end
        if(rx_pkt.ipv4_src_ip!=rm_pkt.ipv4_src_ip)
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] IPv4-Src-IP Error! EXP=0x%8h, but ACT=0x%8h",chn,rm_pkt.ipv4_src_ip,rx_pkt.ipv4_src_ip))
            compare_ok=0;
            return 0;
        end

        if(rm_pkt.L4_type==UDP)
        begin
            if(rx_pkt.udp_sport!=rm_pkt.udp_sport)
            begin
                `uvm_error(test_name,$sformatf("TX Channel[%0d] UDP-sPort Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.udp_sport,rx_pkt.udp_sport))
                compare_ok=0;
                return 0;
            end
            if(rx_pkt.udp_dport!=rm_pkt.udp_dport)
            begin
                `uvm_error(test_name,$sformatf("TX Channel[%0d] UDP-dPort Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.udp_dport,rx_pkt.udp_dport))
                compare_ok=0;
                return 0;
            end
            if(rx_pkt.udp_len!=rm_pkt.udp_len)
            begin
                `uvm_error(test_name,$sformatf("TX Channel[%0d] UDP-Len Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.udp_len,rx_pkt.udp_len))
                compare_ok=0;
                return 0;
            end
        end

        if(rm_pkt.L4_type==TCP)
        begin
            if(rx_pkt.tcp_sport!=rm_pkt.tcp_sport)
            begin
                `uvm_error(test_name,$sformatf("TX Channel[%0d] TCP-sPort Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.tcp_sport,rx_pkt.tcp_sport))
                compare_ok=0;
                return 0;
            end
            if(rx_pkt.tcp_dport!=rm_pkt.tcp_dport)
            begin
                `uvm_error(test_name,$sformatf("TX Channel[%0d] TCP-dPort Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.tcp_dport,rx_pkt.tcp_dport))
                compare_ok=0;
                return 0;
            end
        end

        // if(rx_pkt.ipv4_flags!=rm_pkt.ipv4_flags)
        // begin
            // `uvm_error(test_name,$sformatf("TX Channel[%0d] IPv4 Flags Error! EXP=3'b%3b, but ACT=3'b%3b",chn,rm_pkt.ipv4_flags,rx_pkt.ipv4_flags))
            // compare_ok=0;
            // return 0;
        // end

        if(rx_pkt.ipv4_frag_offset!=rm_pkt.ipv4_frag_offset)
        begin
            `uvm_error(test_name,$sformatf("TX Channel[%0d] IPv4 Frag_offset Error! EXP=0x%4h, but ACT=0x%4h",chn,rm_pkt.ipv4_frag_offset,rx_pkt.ipv4_frag_offset))
            compare_ok=0;
            return 0;
        end

        // if(rm_pkt.payload.size!= rx_pkt.payload.size)
        // begin
            // `uvm_error(test_name,$sformatf("TX Packet Compare Error: the payload size is not same. TX payload size=%0d, but RX payload size=%0d",rm_pkt.payload.size,rx_pkt.payload.size))
            // compare_ok=0;
            // return 0;
        // end
        // else
        // begin
            // foreach(rm_pkt.payload[i])
            // begin
                // if(rm_pkt.payload[i]!=rx_pkt.payload[i])
                // begin
                    // `uvm_error(test_name,$sformatf("TX Packet Compare Error: Payload[%0d]: TX byte=%2h, but RX byte=%2h.",i,rm_pkt.payload[i],rx_pkt.payload[i]))
                    // compare_ok=0;
                    // return 0;
                // end
            // end
        // end

        return compare_ok;
    endfunction

// 从两个MAC�?获取数据，并放入rx_pkt_q 队列
    task get_2mac_pkt();
        int fr_cnt;
        while(1)
        begin
            if(fr_cnt==0)
                #10ns;
            else
                fr_cnt=0;
            if(mac0_mon.rx_pkt_q.size()>0)
            begin
                eth_pkt_item pkt;
                pkt=mac0_mon.rx_pkt_q.pop_front();
                pkt.port=0;
                this.rx_pkt_q.push_back(pkt);
                fr_cnt++;
            end
            if(mac1_mon.rx_pkt_q.size()>0)
            begin
                eth_pkt_item pkt;
                pkt=mac1_mon.rx_pkt_q.pop_front();
                pkt.port=1;
                this.rx_pkt_q.push_back(pkt);
                fr_cnt++;
            end
            tx_online_check();
        end
    endtask

    function void redund_fr_compare(eth_pkt_item pkt0,eth_pkt_item pkt1);
        if(pkt0.pkt_len==pkt1.pkt_len)
        begin
            for(int i=0;i<pkt0.pkt_len;i++)
            begin
				if(i == 9) begin 
					if(pkt0.pkt_data[i][7:2] == pkt1.pkt_data[i][7:2] &&
					((pkt0.port == 0 && pkt0.pkt_data[i][1:0] == 2'b01) || (pkt0.port == 1 && pkt0.pkt_data[i][1:0] == 2'b10)) &&
					((pkt1.port == 0 && pkt1.pkt_data[i][1:0] == 2'b01) || (pkt1.port == 1 && pkt1.pkt_data[i][1:0] == 2'b10)))
						continue;
					else 
						`uvm_error(test_name,$sformatf("TX Compare: XGMII_0 SMAC and XGMII_1 SMAC get packet content different. Chn[%0d], Index=%0d, 0: 0x%2h, 1: 0x%2h",pkt0.channel,i,pkt0.pkt_data[i],pkt1.pkt_data[i]))
				end 
				else begin 
					if(pkt0.pkt_data[i]!=pkt1.pkt_data[i])
					begin
						`uvm_error(test_name,$sformatf("TX Compare: XGMII_0 and XGMII_1 get packet content different. Chn[%0d], Index=%0d, 0: 0x%2h, 1: 0x%2h",pkt0.channel,i,pkt0.pkt_data[i],pkt1.pkt_data[i]))
						if(i>22)//12+4+6, mac+vlan+Rtag
							break;
					end
				end 
            end
        end
        else
            `uvm_error(test_name,$sformatf("The TB receipt frame length between XGMII0 and XGMII1 is different, 0: %0d bytes, 1: %0d bytes",pkt0.pkt_len,pkt1.pkt_len))
    endfunction

    task tx_online_check();
        while(this.rx_pkt_q.size()>0)
        begin
            eth_pkt_item tx_pkt;
            int chn,rm_q_size;
            tx_pkt=this.rx_pkt_q.pop_front();
            chn=get_chn(tx_pkt);

			// 通过配置的冗余通道，判�?当前接收报文的通道号是否�?�确
            if(output_port[chn][1:0]==2'b01)
                if(tx_pkt.port!=0)
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: Output Port Error! EXP Output Port0, but ACT Output Port1",chn))
            if(output_port[chn][1:0]==2'b10)
                if(tx_pkt.port!=1)
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: Output Port Error! EXP Output Port1, but ACT Output Port0",chn))
            
			tx_pkt.channel=chn;
            if(output_port[chn][1:0]==2'b11)
            begin
                if(tx_pkt.is_8021CB)
                begin
                    int cb_chn;
                    // cb_chn=find_tx_cb_comb({tx_pkt.ipv4_dscp[5:3],tx_pkt.ipv4_dst_ip,tx_pkt.ipv4_src_ip});
                    cb_chn=find_tx_cb_comb({tx_pkt.ipv4_dscp[5:3],3'b0,tx_pkt.ipv4_src_ip});
                    if(cb_chn<0)
                    begin
                        `uvm_error(test_name,$sformatf("TX Channel[%0d] cannot find CB Channel!",chn))
                    end
                    else
                    begin
                        if(first_redund_fr_rcvd[cb_chn]==1'b0)
                        begin
                            save_for_redundent_pkt[cb_chn].copy(tx_pkt);
                            first_redund_fr_rcvd[cb_chn]=1'b1;
                        end
                        else
                        begin
                            real delay;
                            delay=tx_pkt.timestamp-save_for_redundent_pkt[cb_chn].timestamp;
                            if(delay>redund_max_delay)
                                redund_max_delay=delay;
                            redund_fr_compare(tx_pkt,save_for_redundent_pkt[cb_chn]);
                            first_redund_fr_rcvd[cb_chn]=1'b0;
                            continue;
                        end
                        if(exp_rtag_sn[cb_chn]!=tx_pkt.R_seq_number)
                            `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: R-Tag SequenceNumber Check Fail, EXP=%0d, but ACT=%0d",chn,exp_rtag_sn[cb_chn],tx_pkt.R_seq_number))
                        exp_rtag_sn[cb_chn]=tx_pkt.R_seq_number + 1'b1;
                    end
                end
                else
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: R-Tag missing!",chn))
            end
            tx_bdwth_recorder(chn,tx_pkt.pkt_len);
            m_axil_vif.tx_chn[chn]=1;
            #10ns;
            m_axil_vif.tx_chn[chn]=0;
            chn_tx_pkt_cnt[chn]++;
            rm_q_size=tx_rm_pkt_q[chn].size();
            if(rm_q_size==0)
                `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: Get a Packet while the RM Queue is empty!",chn))
            else
            begin
                int i;
                while(i<rm_q_size)
                begin
					// 与发送报文进行比�?
                    if(tx_pkt_compare(tx_rm_pkt_q[chn][i],tx_pkt)==0)
                    begin
                        if(i==0)
                        begin
                            $display("EXP:");
                            tx_rm_pkt_q[chn][i].print_pkt();
                            $display("ACT:");
                            tx_pkt.print_pkt();
                        end
                        i++;
                    end
                    else
                        break;
                end
                if(i==rm_q_size)
                    `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: There is no RM Packet Matchs the TX Packet.",chn))
                else
                begin
                    if(i==0)
                    begin
                        real delay;
                        delay=tx_pkt.timestamp-tx_rm_pkt_q[chn][0].timestamp;
                        $display("TX Channel[%0d] Compare: No.%0d(start from 1) Packet Compare OKOKOK!",chn,chn_tx_pkt_cnt[chn]);
                        tx_delay_q.push_back(delay);
                        tx_chn_q.push_back(chn);
                    end
                    else
                        `uvm_error(test_name,$sformatf("TX Channel[%0d] Compare: There is %0d Packets Droped.",chn,i))
                    repeat(i+1)
                    begin
                        eth_pkt_item rm_pkt;
                        rm_pkt=tx_rm_pkt_q[chn].pop_front();
                    end
                end
            end
        end
    endtask

    virtual task rx_online_check();
        int rx_pkt_cnt[RX_CHANNEL_NUM];
        while(1)
        begin
            @rx_buf_wptr_updated;
            #1ns;
            for(int chn=0;chn<RX_CHANNEL_NUM;chn++)
            begin
                while(rx_pkt_buf_q[chn].size()>0)
                begin
                    int rm_q_size;
                    rm_q_size=rx_rm_pkt_buf_q[chn].size();		// DMA接收了一�?通道的数�?，但是RM 队列没有数据
                    
					if(rm_q_size==0)
                    begin
                        `uvm_error(test_name,$sformatf("RX Channel[%0d] Compare: Fill a Packet Buffer while the RM Queue is empty!",chn))
                        rx_pkt_buf_q[chn].delete();
                    end
                    else
                    begin
                        pkt_buffer pb;
                        int i;
                        pb=rx_pkt_buf_q[chn].pop_front();
                        rx_pkt_cnt[chn]++;
                        host_rx_pkt_cnt++;
                        while(i<rm_q_size)
                        begin
                            if(rx_rm_pkt_buf_q[chn][i].compare(pb)==0)
                            begin
                                i++;
                            end
                            else
                                break;
                        end
                        if(i==rm_q_size)
                        begin
                            `uvm_error(test_name,$sformatf("RX Channel[%0d] Compare: There is no RM Packet Buffer Matchs the RX Packet Buffer.",chn))
                            pb.print();
                            $display("While the first Reference Packet Buffer Content is:");
                            rx_rm_pkt_buf_q[chn][0].print();
                        end
                        else
                        begin
                            if(i==0)
                                $display("RX Channel[%0d] Compare: No.%0d(start from 1) Packet Buffer(Payload Length=%0d bytes) Compare OKOKOK!",chn,rx_pkt_cnt[chn],pb.length);
                            else
                            begin
                                `uvm_error(test_name,$sformatf("RX Channel[%0d] Compare: There is %0d Packets Droped.",chn,i))
                                //$display("While the first Reference Packet Buffer Content is:");
                                //rx_rm_pkt_buf_q[chn][0].print();
                            end
                            repeat(i+1) pb=rx_rm_pkt_buf_q[chn].pop_front();
                        end
                    end
                end
            end
        end
    endtask

    function void tx_bdwth_recorder(int chn,int len);
        bit[2:0] pri;
        pri=local_pri[chn];
        if(pri_bytes[pri]==0)
            pri_first_ts[pri]=mac0_mon.sof_ts;
        pri_bytes[pri]+=len;
        pri_ts[pri]=$realtime;

        if(chn_ts0[chn]==0)
        begin
            chn_ts0[chn]=mac0_mon.sof_ts;
            chn_bytes[chn]+=len;
        end
        else
        begin
            tx_chn_bandwidth[chn]=1000*chn_bytes[chn]/(mac0_mon.sof_ts-chn_ts0[chn]);
            chn_bytes[chn]+=len;
        end

        if(chn_sof_ts[chn]==0)
        begin
            chn_sof_ts[chn]=mac0_mon.sof_ts;
            last_pkt_len[chn]=len;
        end
        else
        begin
            real bandwidth;
            bandwidth=1000*last_pkt_len[chn]/(mac0_mon.sof_ts-chn_sof_ts[chn]);//MBps
            tx_chn_bandwidth_q[chn].push_back(bandwidth);
            chn_sof_ts[chn]=mac0_mon.sof_ts;
            last_pkt_len[chn]=len;
        end
    endfunction

    function real variance(int chn,real b_q[$]);
        int size;
        real v,t,avg;
        size=b_q.size();
        for(int i=0;i<size;i++)
            t+=b_q[i];
        avg=t/size;
        bdwth_avg[chn]=avg;
        t=0;
        for(int i=0;i<size;i++)
        begin
            v=b_q[i]-avg;
            t+=v*v;
        end
        v=t/(size-1);
        return v;
    endfunction


    function void save_bandwidth(int chn,real bandwidth);
        integer file_handle;
        file_handle=$fopen($sformatf("BandWidth_%0d.txt",chn),"a");
        $fwrite(file_handle,"%f \n",bandwidth);
        $fclose(file_handle);
    endfunction

    function void save_cfg(string file_name,string wr_rd,bit[31:0] addr,bit[31:0] wdata);
        integer file_handle;
        file_handle=$fopen(file_name,"a");
        $fwrite(file_handle,"%s %8h %8h\n",wr_rd,addr,wdata);
        $fclose(file_handle);
    endfunction

    function eth_pkt_array do_udp_frag(eth_pkt_item big_pkt);
        eth_pkt_item pkt_array[];
        bit[31:0] udp_offset,pld_offset,idx,frag_cnt,len;//udp_offset=IP Payload Offset
        if(big_pkt.payload_len>FIRST_FRAG_PLD_LEN)
        begin
            len=(big_pkt.payload_len-FIRST_FRAG_PLD_LEN)/(FIRST_FRAG_PLD_LEN+UDP_HEADER_LENGTH)+1;
            if((big_pkt.payload_len-FIRST_FRAG_PLD_LEN)%(FIRST_FRAG_PLD_LEN+UDP_HEADER_LENGTH))
                len++;
            pkt_array=new[len];
            while(idx<big_pkt.payload_len)
            begin
                eth_pkt_item frag_pkt;
                frag_pkt=eth_pkt_item::type_id::create("frag_pkt");
                frag_pkt.copy(big_pkt);
                pld_offset=idx;
                if(idx==0)
                begin
                    len=FIRST_FRAG_PLD_LEN;
                    frag_pkt.ipv4_flags=3'b001;
                    idx+=FIRST_FRAG_PLD_LEN;
                    frag_pkt.ipv4_frag_offset=13'h0;
                end
                else
                begin
                    frag_pkt.L4_type=L4_NONE;
                    if(big_pkt.payload_len-pld_offset<=FIRST_FRAG_PLD_LEN+UDP_HEADER_LENGTH)
                    begin
                        frag_pkt.ipv4_flags=3'b010;//The last fragment
                        len=big_pkt.payload_len-pld_offset;
                    end
                    else
                    begin
                        frag_pkt.ipv4_flags=3'b001;
                        len=FIRST_FRAG_PLD_LEN+UDP_HEADER_LENGTH;
                    end
                    idx+=FIRST_FRAG_PLD_LEN+UDP_HEADER_LENGTH;
                    udp_offset=pld_offset+UDP_HEADER_LENGTH;
                    frag_pkt.ipv4_frag_offset=udp_offset[15:3];
                end
                //$display("Fragment[%0d]: pld_offset=%0d, payload_length=%0d",frag_cnt,pld_offset,len);
                frag_pkt.payload_len=len;
                frag_pkt.payload=new[len];
                for(int i=0;i<len;i++)
                    frag_pkt.payload[i]=big_pkt.payload[pld_offset+i];
                if(frag_cnt==0)
                begin
                    frag_pkt.set_L4_chksum_zeros=1;
                    frag_pkt.set_udp_len=1;
                end
                frag_pkt.pkt_pack();
                //frag_pkt.print_pkt();
                //frag_pkt.print_header();
                pkt_array[frag_cnt]=frag_pkt;
                frag_cnt++;
            end
        end
        else
        begin
            eth_pkt_item frag_pkt;
            frag_pkt=eth_pkt_item::type_id::create("frag_pkt");
            frag_pkt.copy(big_pkt);
            pkt_array=new[1];
            pkt_array[0]=frag_pkt;
        end
        return pkt_array;
    endfunction

    function pkt_buffer pkt_to_buf(eth_pkt_item pkt);
        int chn;
        pkt_buffer pkt_buf;
        chn=pkt.channel;
        pkt_buf=new();
        pkt_buf.channel =chn;
        if(pkt.ipv4_frag_offset==0)
            pkt_buf.sof     =1;
        if(pkt.ipv4_flags[0]==1'b0)
            pkt_buf.eof     =1;
        if(chn<SOCKET_CHANNEL)
        begin
            pkt_buf.pack_buf(pkt.pkt_len);
            for(int i=0;i<pkt.pkt_len;i++)
                pkt_buf.data[i+16]=pkt.pkt_data[i];
        end
        else
        begin
            pkt_buf.pri     =pkt.ipv4_dscp[5:0];
            pkt_buf.sip     =pkt.ipv4_src_ip;
            pkt_buf.sport   =pkt.udp_sport;
            pkt_buf.ip_id   =pkt.ipv4_id;
            if(pkt.ipv4_frag_offset==0)
                pkt_buf.offset  =0;
            else
                pkt_buf.offset  =(pkt.ipv4_frag_offset-1)*8;
            
			//if(pkt_buf.sof==1)
                pkt_buf.num_4k=(pkt.udp_len-8)/4096;
            //else
            //    pkt_buf.num_4k=0;

            pkt_buf.pack_buf(pkt.payload_len);
            for(int i=0;i<pkt.payload_len;i++)
                pkt_buf.data[i+16]=pkt.payload[i];
        end
        return pkt_buf;
    endfunction

// 根据传入的网络数�?包，提取相关信息，填充到DMA 传输描述符中
    function void set_pkt_dsc(eth_pkt_item pkt);
        pkt_description pkt_dsc;
        int chn;
        bit[7:0] bytes_q[$];
        chn=pkt.channel;
        pkt_dsc=new();
        pkt_dsc.sof=1;
        pkt_dsc.eof=1;
        pkt_dsc.streamid=chn;
        if(chn<SOCKET_CHANNEL)
        begin
            pkt_dsc.length=pkt.pkt_len;
            // pkt_dsc.f=0;
            for(int i=0;i<pkt.pkt_len;i++)
                bytes_q.push_back(pkt.pkt_data[i]);
        end
        else
        begin
            pkt_dsc.length=pkt.payload_len;
            for(int i=0;i<pkt.payload_len;i++)
                bytes_q.push_back(pkt.payload[i]);

            // 如果长度大于20，则将数�?放置�? 数据缓存
            // if(pkt.payload_len>20)
            // begin
            //     for(int i=0;i<pkt.payload_len;i++)
            //         bytes_q.push_back(pkt.payload[i]);
            //     pkt_dsc.f=0;
            // end
            // else
            // 否则，放�?于描述�?�中
            //     pkt_dsc.f=1;
        end
        pkt_dsc.channel=chn;
        

        if( chn >= SOCKET_CHANNEL )
        begin
            pkt_dsc.dport=pkt.udp_dport;
            pkt_dsc.dip=pkt.ipv4_dst_ip;

			pkt_dsc.dscp=pkt.ipv4_dscp;
			pkt_dsc.dmac = pkt.dst_mac;
        end

        // bytes_q数据缓存有数，则申�?�物理地址PA，并将PA存储于描述�?�中
        if(bytes_q.size()>0)
            pkt_dsc.pa=load_tx_pages(chn,bytes_q);
        pkt_dsc.pack();         // 调用class 的pack 完成对描述�?�报文头的封�?
        
        //按照之前做法，�?�果FAST使能，则将payload 数据放于描述符中
        // bytes_q 不在存储数据
        // if(pkt_dsc.f==1)
        // begin
        //     for(int i=0;i<pkt.payload_len;i++)
        //         pkt_dsc.data[12+i]=pkt.payload[i];
        // end
        load_tx_pkt_dsc_page(chn,pkt_dsc);
    endfunction

    function void load_tx_pkt_dsc_page(int chn,pkt_description pkt_dsc);
        
        int offset;
        offset=tx_buf_wptr[chn]*PKT_DSC_SIZE;

        for(int i=0;i<PKT_DSC_SIZE;i++)
            tx_pkt_dsc_page[chn].payload[offset+i]=pkt_dsc.data[i];
        if(tx_buf_wptr[chn]==tx_page_num[chn]-1)
            tx_buf_wptr[chn]=0;
        else
            tx_buf_wptr[chn]++;//update the tx-buffer write pointor.

        pkt_dsc.print();
    endfunction

    function void rx_buf_to_pkt(int chn,ref bit[7:0] bytes_q[$]);
        int bytes;
        bit[7:0] d[16];
        bit[3:0] di;
        while(bytes_q.size()>0)
        begin
            d[di++]=bytes_q.pop_front();
            bytes++;
            if(di==0)
            begin
                pkt_buffer pb;
                pb=new();
                pb.unpack_buf(d);
                if(pb.length==0)
                begin
                    `uvm_error(test_name,"Packet Buffer unpack Error! The length field is 0")
                    $display("Host had processed %0d bytes",bytes);
                    bytes_q={};
                    pb.print();
                    break;
                end
                if(pb.channel!=chn)
                begin
                    `uvm_error(test_name,$sformatf("Packet Buffer unpack Error! The packet_descriptor.channel=%0d, but the DMA-Write Channel mapping by Address is %0d",pb.channel,chn))
                    $display("Host had processed %0d bytes",bytes);
                    bytes_q={};
                    pb.print();
                    break;
                end
                for(int j=0;j<pb.buf_len-16;j++)
                begin
                    if(bytes_q.size()>0)
                    begin
                        pb.data[16+j]=bytes_q.pop_front();
                        bytes++;
                    end
                    else
                    begin
                        `uvm_error(test_name,"Packet Buffer Descriptor Error. The Length from RX_WPTR-RX_RPTR is less than the accumulation of the Buffer-Length field of Packet Buffer Descritpors")
                        break;
                    end
                end
                //$display("bytes_q size=%0d",bytes_q.size());
                //pb.print("get pb from pages");
                rx_pkt_buf_q[chn].push_back(pb);
            end
        end
    endfunction

    function bit[63:0] load_tx_pages(int chn,ref bit[7:0] bytes_q[$]);
        bit[63:0] pkt_store_addr;
        int idx;

        idx=tx_buf_wptr[chn];           // 当前通道描述符缓存的wptr 位置，存放当前�?�写入的描述�?

        tx_page[chn][idx].reset_page(bytes_q.size());
        
        regen_page_address(tx_page[chn][idx]);
        pkt_store_addr=tx_page[chn][idx].address;
        tx_page[chn][idx].load_page(0,bytes_q);
        //tx_page[chn][idx].print("Load Done");
        return pkt_store_addr;
    endfunction

    function void unload_rx_buf(int chn, buf_ptr start_rptr,int len);
        bit[7:0] bytes_q[$];
        int r_len,offset,idx;
        r_len=len;
        offset=start_rptr.offset;
        idx=start_rptr.idx;
        $display("RX Channel[%0d]: Pages are going to be unloaded, there would be %0d bytes, the original rx_buf_rptr.idx=%0d, rx_buf_rptr.offset=%0d",chn,len,idx,offset);
        while(r_len>0)
        begin
            rx_page[chn][idx].unload_page(offset,r_len,bytes_q);		// 将数�?从�?�应rx_page的缓存中提取到bytes_q
            if(offset==PAGE_SIZE/16)//buffer alter
            begin
                offset=0;
                if(idx==rx_page_num[chn]-1)
                    idx=0;
                else
                    idx++;
            end
        end
        $display("RX Pages are unloaded, now the rx_buf_rptr should be: idx=%0d, offset=%0d",idx,offset);
        rx_buf_to_pkt(chn,bytes_q);
    endfunction

    function void unload_reassem_buf(int blk);
        pkt_buffer pb;
        int idx,offset,r_len;
        bit[7:0] bytes_q[$];
        bit[7:0] d[16];
        pb=new();
        for(int i=0;i<16;i++)
            d[i]=reassem_page[blk][0].payload[i];
        pb.unpack_buf(d);
        r_len=pb.length;//the reassembly data length, without W0-W3
        idx=0;
        offset=1;//exclude the W0-W3
        while(r_len>0)
        begin
            reassem_page[blk][idx].unload_page(offset,r_len,bytes_q);
            if(r_len>0)//buffer hop
            begin
                offset=0;
                if(idx==REASSEM_PAGE_NUM-1)
                    `uvm_error(test_name,$sformatf("Reassembly Data Length=%0d, Error!",pb.length))
                else
                    idx++;
            end
        end
        for(int i=0;i<pb.length;i++)
            pb.data[i]=bytes_q.pop_front();
        if(pb.channel<RX_CHANNEL_NUM)
            rx_pkt_buf_q[pb.channel].push_back(pb);
        else
            `uvm_error(test_name,$sformatf("The Channel=%0d of W0-W3 of Reassembly Pages is Error, exceeds RX_CHANNEL_NUM=%0d",pb.channel,RX_CHANNEL_NUM))
    endfunction

    function int get_data_len(int chn, buf_ptr start_ptr, buf_ptr end_ptr);
        int len,buf_num;
        if(end_ptr.idx<start_ptr.idx)
            buf_num=rx_page_num[chn]-start_ptr.idx+end_ptr.idx;
        else
            buf_num=end_ptr.idx-start_ptr.idx;
        //if(buf_num>0)
        //    $display("get_data_len: end_ptr.idx=%0d, start_ptr.idx=%0d, buf_num=%0d",end_ptr.idx,start_ptr.idx,buf_num);
        if(buf_num==0)//RX wptr and rptr in the same page
        begin
            if(end_ptr.offset<start_ptr.offset)//the wptr.offset<rptr.offset
                len=rx_page_num[chn]*PAGE_SIZE - (start_ptr.offset - end_ptr.offset)*16;
            else
                len=(end_ptr.offset-start_ptr.offset)*16;
        end
        else
        begin
            len=PAGE_SIZE-start_ptr.offset*16;
            len+=end_ptr.offset*16;
            len+=(buf_num-1)*PAGE_SIZE;
        end
        return len;
    endfunction

    function int get_rx_used_bytes(int chn);
        int used_bytes;
        used_bytes=get_data_len(chn,rx_buf_rptr[chn],rx_buf_wptr[chn]);
        return used_bytes;
    endfunction

    function int get_tx_used_page_num(int chn);
		  // $display("tx_page_num[%0d]: %0d; get_tx_avail_page_num(%0d): %0d", chn,tx_page_num[chn],chn, get_tx_avail_page_num(chn));
        return tx_page_num[chn]-get_tx_avail_page_num(chn);          //all of tx_pages should never be occupied 
    endfunction

    function int get_tx_avail_page_num(int chn);
        int avail_page_num;
        if(tx_buf_wptr[chn]<tx_buf_rptr[chn])
            avail_page_num=tx_buf_rptr[chn]-tx_buf_wptr[chn];
        else
            avail_page_num=tx_page_num[chn]-(tx_buf_wptr[chn]-tx_buf_rptr[chn]);
        return avail_page_num;
    endfunction

    function int get_all_tx_used_page_num(bit print_en=0);
        int all_of_used_pages;
        for(int chn=0;chn<TX_CHANNEL_NUM;chn++)
        begin
            all_of_used_pages+=get_tx_used_page_num(chn);
            if(print_en)
            begin
                if(get_tx_used_page_num(chn)>0)
                    $display("Channel[%0d]: used pages=%0d,tx_buf_wptr=%0d,tx_buf_rptr=%0d",chn,get_tx_used_page_num(chn),tx_buf_wptr[chn],tx_buf_rptr[chn]);
            end
        end
        return all_of_used_pages;
    endfunction

    function int get_all_tx_avail_page_num();
        int all_of_avail_pages;
        for(int chn=0;chn<TX_CHANNEL_NUM;chn++)
            all_of_avail_pages+=get_tx_avail_page_num(chn);
        return all_of_avail_pages;
    endfunction

    function int chn_search_for_ip_frag(eth_pkt_item pkt);//identification
        bit match;
        int chn;
        for(int i=0;i<tuple3_q.size();i++)
        begin
            if(tuple3_q[i][79:0]=={pkt.ipv4_src_ip,pkt.ipv4_dst_ip,pkt.ipv4_id})
            begin
                match=1;
                chn=tuple3_q[i][95:80];
                if(pkt.ipv4_flags[0]==1'b0)// the last fragment
                    tuple3_q.delete(i);
                return chn;
            end
        end
        if(match==0)
        begin
            `uvm_error(test_name,$sformatf("there is no IP Reassemble 3 tuples for SIP=0x%h, DIP=0x%h, IP_ID=0x%h",pkt.ipv4_src_ip,pkt.ipv4_dst_ip,pkt.ipv4_id))
            return -1;
        end
    endfunction

    function int get_chn(eth_pkt_item pkt);
        int chn;
        if(pkt.ipv4_frag_offset!=0)//the IP fragment
        begin
            chn=chn_search_for_ip_frag(pkt);
            if(chn<0)
                return SOCKET_CHANNEL;
            else
                return chn;
        end
        //in the case ipv4_offset=0
        for(chn=0;chn<TX_CHANNEL_NUM;chn++)
        begin
            if(pkt.udp_dport==remote_port[chn] && pkt.udp_sport==local_port[chn])
            begin
                if(pkt.ipv4_flags[1:0]==2'b01)//the first IP fragment
                    tuple3_q.push_back({chn[15:0],pkt.ipv4_src_ip,pkt.ipv4_dst_ip,pkt.ipv4_id});
                return chn;
            end
        end
        return SOCKET_CHANNEL;
    endfunction

    task flush_tx_pages(int thrt,int timer=5000);
        int all_tx_used_pages,wait_cnt;
        all_tx_used_pages=get_all_tx_used_page_num();
        while(all_tx_used_pages>thrt)
        begin
            #1us;
            if(all_tx_used_pages>get_all_tx_used_page_num())
                wait_cnt=0;
            else
                wait_cnt++;
            if(wait_cnt>timer)
            begin
                `uvm_error(test_name,"TestBench Timeout! Some pages are still waiting for read....")
                break;
            end
            all_tx_used_pages=get_all_tx_used_page_num();
        end
        if(wait_cnt<timer)
            $display("DUT Read almost all of TX Pages. Now All of the un-read pages is %0d, @%t",all_tx_used_pages,$realtime);
        else
            $display("There are still %0d TX un-read pages. @%t",all_tx_used_pages,$realtime);
    endtask

    function int_array gen_rand_diff_elements(int num,int min,int max);
        int a[];
        int i;
        if(min+num>max || num<2)
            `uvm_fatal("gen_rand_diff_elements","wrong parameters")
        a=new[num];
        while(i<num)
        begin
            bit same;
            same=0;
            void'(std::randomize(a[i])with{a[i] inside{[min:max]};});
            for(int j=0;j<num;j++)
            begin
                if(j!=i && a[i]==a[j])
                begin
                    same=1;
                    break;
                end
            end
            if(same==0)
                i++;
        end
        return a;
    endfunction


endclass
