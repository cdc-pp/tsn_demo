class udp_extends_eth10g extends eth10g_base_test;


    `uvm_component_utils(udp_extends_eth10g)

    function new(string name="udp_extends_eth10g");
        super.new(name);
    endfunction

    
//---------------------------------------------------------------------------------------
// udp发送组包任务                                                                                    
//---------------------------------------------------------------------------------------
    virtual task gen_tx_q0_msg(int t_1us,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge lb_vif.clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[17:max_len]};};
            gen_tx_msg(0,msg_len);
            @(posedge lb_vif.tx_q0_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    virtual task gen_tx_q3_msg(int t_1us,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge lb_vif.clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[17:max_len]};};
            gen_tx_msg(3,msg_len);
            @(posedge lb_vif.tx_q3_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    virtual task gen_tx_q5_msg(int t_1us,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge lb_vif.clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[17:max_len]};};
            gen_tx_msg(5,msg_len);
            @(posedge lb_vif.tx_q5_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    virtual task gen_tx_q6_msg(int t_1us,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge lb_vif.clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[17:max_len]};};
            gen_tx_msg(6,msg_len);
            @(posedge lb_vif.tx_q6_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask
    virtual task gen_tx_q7_msg(int t_1us,int max_len);
        int msg_len;
        while(1)
        begin
            repeat(t_1us) #1us;
            @(posedge lb_vif.clk);
            #300ps;
            std::randomize(msg_len) with{msg_len inside{[17:max_len]};};
            gen_tx_msg(7,msg_len);
            @(posedge lb_vif.tx_q7_empty);
            if(tx_buf_used_cnt>tx_buf_used_num)
                break;
        end
    endtask

    function void gen_tx_msg(bit[5:0] pri, int msg_len);
        int tx_buf_num;
        tx_buf_num=load_tx_buf(chn,msg_len,pri);//chn,msg_len, pri
        if(tx_buf_num<0)
            `uvm_fatal(test_name,"Lack of DMA TX Avaliable Buffer")
        tx_buf_used_cnt+=tx_buf_num;
    endfunction


    function int load_tx_buf(int msg_len,bit[5:0] pri);
        int msg_data_offset,buf_num,buf_data_len,buf_len;
        bit[31:0] wdata;//用于配置发送索引号 
        bit[10:0] dma_rd_num;
        if(pri==0)//Q0 buf
        begin
            bit[11:0] idx;
            bit[9:0]  q0_len;
            fc_frame els_fr;
            fc_frame rm_els_fr;
            if(msg_len>Q0_MAX_UDP_LEN)
                `uvm_fatal("LOAD TX BUFFER",$sformatf("Load ELS when the message length > %0d",Q0_MAX_UDP_LEN))
            if(tx_release_buf_q.size()>0)
                idx=tx_release_buf_q.pop_front();
            else
                return -1;
            els_fr=fc_els_gen(chn,msg_len,RANDOM);//SOF/FC_HEADER/CRC/EOF
            rm_els_fr=new();
            rm_els_fr.copy(els_fr);
            tx_els_rm_q[chn].push_back(rm_els_fr);
            els_len=(els_fr.fc_frame_data.size()+8)/4;
            buf_len=els_fr.fc_frame_data.size()+8+16;//ELS_Frame length, 8=SOF/EOF, 16=W0W1 + Desc0

            buf_num=1;
            tx_buf[idx].sop=1;
            tx_buf[idx].eop=1;
            tx_buf[idx].asm_els=0;
            tx_buf[idx].channel=chn;
            tx_buf[idx].fc_priority={5'h0,pri};
            tx_buf[idx].msg_length=els_len*4;
            dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
            wdata={tx_buf[idx].asm_els,tx_buf[idx].channel,idx[11:0],dma_rd_num};
            tx_buf[idx].pack_buf(buf_len-8);
            tx_buf[idx].print(idx);
            tx_buf_idx_push(pri,wdata);
            tx_buf[idx].payload[12]=els_len[7:0];
            tx_buf[idx].payload[13]={6'h0,els_len[9:8]};
            for(int i=16;i<buf_len;i++)
            begin
                case(i)
                           16:tx_buf[idx].payload[i]=els_fr.sof[31:24];
                           17:tx_buf[idx].payload[i]=els_fr.sof[23:16];
                           18:tx_buf[idx].payload[i]=els_fr.sof[15:8];
                           19:tx_buf[idx].payload[i]=els_fr.sof[7:0];
                    buf_len-4:tx_buf[idx].payload[i]=els_fr.eof[31:24];
                    buf_len-3:tx_buf[idx].payload[i]=els_fr.eof[23:16];
                    buf_len-2:tx_buf[idx].payload[i]=els_fr.eof[15:8];
                    buf_len-1:tx_buf[idx].payload[i]=els_fr.eof[7:0];
                    default:
                        tx_buf[idx].payload[i]=els_fr.fc_frame_data[i-20];
                endcase
            end
        end
        else
        begin
            msg_data_offset=0;
            if(msg_len<=ASM_MAX_PLD_LEN)
            begin
                bit[11:0] idx;
                if(tx_release_buf_q.size()>0)
                    idx=tx_release_buf_q.pop_front();
                else
                    return -1;
                tx_buf[idx].asm_els=1;
                buf_num=1;
                tx_buf[idx].sop=1;
                tx_buf[idx].eop=1;
                tx_buf[idx].fc_priority={5'h0,pri};
                tx_buf[idx].channel=chn;
                tx_buf[idx].msg_length=msg_len;
                buf_len=msg_len+8;
                dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
                wdata={tx_buf[idx].asm_els,tx_buf[idx].channel,idx[11:0],dma_rd_num};
                tx_buf[idx].pack_buf(msg_len);
                begin
                    fc_frame rm_fr;
                    rm_fr=new();
                    rm_fr.payload=new[msg_len];
                    rm_fr.payload_len=msg_len;
                    for(int i=0;i<msg_len;i++)//excluding w0w1
                        rm_fr.payload[i]=tx_buf[idx].payload[i+8];
                    tx_reference_frame_q[chn].push_back(rm_fr);
                end
                tx_buf[idx].print(idx);
                tx_buf_idx_push(pri,wdata);
            end
            else
            begin
                fc_frame rm_fr;
                if(pri>0)
                    `uvm_fatal("LOAD TX BUFFER",$sformatf("Load Event/Urgent when the message length > %0d",ASM_MAX_PLD_LEN))
                buf_num=msg_len/FLOW_BUF_MAX;
                if(msg_len%FLOW_BUF_MAX);
                    buf_num++;
                if(tx_release_buf_q.size()<buf_num)
                    return -1;
                rm_fr=new();
                rm_fr.payload=new[msg_len];
                for(int buf_cnt=0;buf_cnt<buf_num;buf_cnt++)
                begin
                    bit[11:0] idx;//make idx in the range of 4096
                    idx=tx_release_buf_q.pop_front();
                    if(buf_cnt==0)
                        tx_buf[idx].sop=1;
                    else
                        tx_buf[idx].sop=0;
                    if(buf_cnt==buf_num-1)
                    begin
                        tx_buf[idx].eop=1;
                        buf_data_len=msg_len-msg_data_offset;
                    end
                    else
                    begin
                        buf_data_len=FLOW_BUF_MAX;
                        msg_data_offset+=buf_data_len;
                        tx_buf[idx].eop=0;
                    end
                    tx_buf[idx].fc_priority={5'h0,pri};
                    tx_buf[idx].channel=chn;
                    tx_buf[idx].asm_els=1;
                    tx_buf[idx].msg_length=msg_len;
                    buf_len=buf_data_len+8;
                    dma_rd_num=buf_len[31:7] + |buf_len[6:0];//how many 128Bytes, include W0W1(8bytes)
                    wdata={tx_buf[idx].asm_els,tx_buf[idx].channel,idx[11:0],dma_rd_num};
                    tx_buf[idx].pack_buf(buf_data_len);
                    for(int i=0;i<buf_data_len;i++)//excluding w0w1
                        rm_fr.payload[rm_fr.payload_len+i]=tx_buf[idx].payload[i+8];
                    rm_fr.payload_len+=buf_data_len;
                    tx_buf[idx].print(idx);
                    tx_buf_idx_push(pri,wdata);
                end
                tx_reference_frame_q[chn].push_back(rm_fr);
            end
        end
        return buf_num;
    endfunction

    






endclass