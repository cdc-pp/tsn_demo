parameter bit[31:0] SIGN_PATTERN0=32'hbeefbeef;
parameter bit[31:0] SIGN_PATTERN1=32'h0c0ffee0;
class eth_pkt_item extends eth_L2_item;

    bit[7:0]        pkt_data[];
    int             pkt_len;
    rand bit[15:0]  gap;
    rand bit[15:0]  channel;
    rand bit	  	port;
    bit[15:0]       sn;
    bit             for_lacp;//link aggregation control protocol, IEEE 802.3ad
    bit             for_replict;//frame replication and elimination for reliability, IEEE 802.1cb
    real            timestamp;

    `uvm_object_utils_begin(eth_pkt_item)
        `uvm_field_array_int(pkt_data,UVM_DEFAULT)
        `uvm_field_int(pkt_len,UVM_DEFAULT)
        `uvm_field_int(gap,UVM_DEFAULT)
        `uvm_field_int(channel,UVM_DEFAULT)
        `uvm_field_int(port,UVM_DEFAULT)
        `uvm_field_int(sn,UVM_DEFAULT)
        `uvm_field_int(for_lacp,UVM_DEFAULT)
        `uvm_field_int(for_replict,UVM_DEFAULT)
        `uvm_field_real(timestamp,UVM_DEFAULT)
    `uvm_object_utils_end

    constraint eth_c {
        solve L4_type before L3_type;
        solve L4_type before L2_type;
        solve L3_type before eth_type;

        gap != 0;
        
        if(L4_type==L4_NONE){
            L3_type==L3_NONE;
            L2_type inside{ARP,AVTP,PTP,AUTH,MAC_CTL};
        }
        else{
            L3_type==IPV4;//ipv6 is not support this version
            L2_type==IP;
        }

        if(L4_type==TCP)
            ipv4_protocol==L3_TCP_PROTOCOL;
        if(L4_type==UDP)
            ipv4_protocol==L3_UDP_PROTOCOL;
        if(L4_type==ICMP)
            ipv4_protocol==L3_ICMPV4_PROTOCOL;
        if(L4_type==IGMP)
            ipv4_protocol==L3_IGMPV4_PROTOCOL;
        if(L4_type==TCP)
            ipv6_next_header==L3_TCP_PROTOCOL;
        if(L4_type==UDP)
            ipv6_next_header==L3_UDP_PROTOCOL;
        if(L4_type==ICMP)
            ipv6_next_header==L3_ICMPV6_PROTOCOL;

    }

    function new(string name="eth_pkt_item");
        super.new(name);
    endfunction

    function void pkt_pack();
        int header_len;
		// print_payload();
        if(L2_type==IP)
        begin
            load_pseudo_header();
            header_len=L4_header_pack(pseudo_header);
            header_len+=L3_header_pack();
            header_len+=L2_header_pack();
            pkt_len=header_len+payload_len;
            pkt_data=new[pkt_len];
            pkt_data={L2_header,L3_header,L4_header,payload};
        end
        if(L2_type==ARP)
        begin
            header_len=L2_header_pack();
            arp_pack();
            pkt_len=header_len+ARP_DATA_LENGTH;
            pkt_data=new[pkt_len];
            pkt_data={L2_header,arp_data};
        end
        if(L2_type==AVTP)
        begin
            header_len=L2_header_pack();
            header_len+=avtp_header_pack();
            pkt_len=header_len+payload_len;
            pkt_data=new[pkt_len];
            pkt_data={L2_header,avtp_header,payload};
        end
        if(L2_type==MAC_CTL)
        begin
            bit[7:0] opcode[2];
            {opcode[1],opcode[0]}=PFC_OPCODE;
            header_len=L2_header_pack();
            pfc_pack();
            pkt_len=header_len+2+PFC_DATA_LENGTH;
            pkt_data=new[pkt_len];
            pkt_data={L2_header,opcode,pfc_data};
            add_padding();
        end
    endfunction

    function void add_padding();
        bit[7:0] padding_bytes[];
        if(pkt_len<60)
        begin
            padding_bytes=new[60-pkt_len];
            pkt_len+=padding_bytes.size();
            pkt_data={pkt_data,padding_bytes};
        end
    endfunction

    function int L2_parse();
        int idx;
        bit[15:0] data_2B;
        if(pkt_data.size!=pkt_len)
            `uvm_fatal("Ethernet Packet L2 Parse",$sformatf("packet unpack ERROR! pkt_data.size=%0d, but pkt_len=%0d",pkt_data.size,pkt_len))
        if(pkt_len<14)
        begin
            `uvm_error("Ethernet Packet L2 Parse",$sformatf("Receive packet with pkt_len=%0d, is less than 14, ERROR!",pkt_len))
            return -1;
        end
        idx=12;
        while(idx<pkt_len)
        begin
            data_2B={pkt_data[idx],pkt_data[idx+1]};
            case(data_2B)
                VLAN_FLAG://8100
                begin
                    vlan_on=1'b1;
                    idx+=4;
                end
                R_TAG_FLAG:
                begin
                    if(is_8021CB)
                        `uvm_error("Ethernet Packet L2 Parse","Receive a packet with 2 R_TAGs")
                    is_8021CB=1'b1;
                    idx+=6;
                end
                ETH_TYPE_IPV4:
                begin
                    L2_type=IP;
                    L3_type=IPV4;
                    idx+=2;
                    break;
                end
                ETH_TYPE_IPV6:
                begin
                    L2_type=IP;
                    L3_type=IPV6;
                    idx+=2;
                    break;
                end
                ETH_TYPE_ARP:
                begin
                    L2_type=ARP;
                    L3_type=L3_NONE;
                    idx+=2;
                    break;
                end
                ETH_TYPE_AVTP:
                begin
                    L2_type=AVTP;
                    L3_type=L3_NONE;
                    idx+=2;
                    break;
                end
                ETH_TYPE_PTP:
                begin
                    L2_type=PTP;
                    L3_type=L3_NONE;
                    idx+=2;
                    break;
                end
                ETH_TYPE_AUTH:
                begin
                    L2_type=AUTH;
                    L3_type=L3_NONE;
                    idx+=2;
                    break;
                end
                ETH_TYPE_MAC_CTL:
                begin
                    L2_type=MAC_CTL;
                    L3_type=L3_NONE;
                    idx+=2;
                    break;
                end
                default:
                begin
                    `uvm_error("Ethernet Packet L2 Parse",$sformatf("Receive packet with unknown type/tag=0x%4h, L2 Parse Fail!",data_2B))
                    return -1;
                end
            endcase
        end
        L2_header=new[idx];
        for(int i=0;i<idx;i++)
            L2_header[i]=pkt_data[i];
        L2_header_unpack();
        return idx;
    endfunction

    function int pkt_unpack();
        int L2_header_len;
        L2_header_len=L2_parse();
        if(L2_header_len<0)
            return -1;
        if(L2_type==IP && L3_type==IPV4)
            parser_ipv4(L2_header_len);
        if(L2_type==ARP)
        begin
            if(L2_header_len+ARP_DATA_LENGTH>pkt_len)
                `uvm_fatal("ARP unPACK",$sformatf("ARP Packet Format Error: Packet Length=%0d, L2_header_len=%0d, ARP data length is less than %0d",pkt_len,L2_header_len,ARP_DATA_LENGTH))
            arp_data=new[ARP_DATA_LENGTH];
            for(int i=0;i<ARP_DATA_LENGTH;i++)
                arp_data[i]=pkt_data[L2_header_len+i];
            arp_unpack();
        end
        if(L2_type==AVTP)
        begin
            avtp_header=new[AVTP_HEADER_LENGTH];
            for(int i=0;i<AVTP_HEADER_LENGTH;i++)
                avtp_header[i]=pkt_data[L2_header_len+i];
            avtp_header_unpack();
        end
        if(L2_type==MAC_CTL)
        begin
            if({pkt_data[L2_header_len],pkt_data[L2_header_len+1]}!=PFC_OPCODE)
                `uvm_fatal("PFC UNPACK","OPCODE rather than PFC in MAC_CONTROL is not supported!")
            pfc_data=new[PFC_DATA_LENGTH];
            for(int i=0;i<PFC_DATA_LENGTH;i++)
                pfc_data[i]=pkt_data[L2_header_len+2+i];
            pfc_unpack();
        end
        return 1;
    endfunction

    function void parser_ipv4(int offset);
        int idx;
        idx=offset;
        L3_header=new[IPV4_HEADER_LENGTH];
        for(int i=0;i<IPV4_HEADER_LENGTH;i++)
            L3_header[i]=pkt_data[idx++];
        L3_header_unpack();
        check_L3_chksum();
        if(ipv4_len!=pkt_len-idx+IPV4_HEADER_LENGTH)
        begin
            if(ipv4_len<pkt_len-idx+IPV4_HEADER_LENGTH && pkt_len==60)
                $display("IPv4 Length: parser-ipv4-len=%0d, but pkt_len=%0d, IPv4 header offset=%0d, padding exists",ipv4_len,pkt_len,idx);
            else
                `uvm_error("Parser_IPv4",$sformatf("IPv4 Length: parser-ipv4-len=%0d, but pkt_len=%0d, IPv4 header offset=%0d, ipv4_len ERROR",ipv4_len,pkt_len,idx))
        end
        if(L4_type==UDP)
        begin
            if(ipv4_frag_offset==13'h0)
            begin
                L4_header=new[UDP_HEADER_LENGTH];
                for(int i=0;i<UDP_HEADER_LENGTH;i++)
                    L4_header[i]=pkt_data[idx++];
                L4_header_unpack();
                if(udp_len!=ipv4_len-IPV4_HEADER_LENGTH)
                begin
                    if(ipv4_flags[1:0]!=2'b01)
                        `uvm_error("Parser_IPv4",$sformatf("UDP Length Error, parser-udp-len=%0d, but ipv4_len=%0d, UDP header offset=%0d",udp_len,ipv4_len,idx))
                    payload_len=ipv4_len-IPV4_HEADER_LENGTH-UDP_HEADER_LENGTH;
                end
                else
                    payload_len=udp_len-UDP_HEADER_LENGTH;
            end
            else
                payload_len=ipv4_len-IPV4_HEADER_LENGTH;//udp fragment without UDP header.
        end
        if(L4_type==TCP)
        begin
            L4_header=new[TCP_HEADER_LENGTH];
            for(int i=0;i<TCP_HEADER_LENGTH;i++)
                L4_header[i]=pkt_data[idx++];
            L4_header_unpack();
            payload_len=ipv4_len-IPV4_HEADER_LENGTH-TCP_HEADER_LENGTH;
        end
        if(L4_type==L4_NONE)//is the udp fragment and UDP header does not exist
            payload_len=ipv4_len-IPV4_HEADER_LENGTH;
        payload=new[payload_len];
        for(int i=0;i<payload_len;i++)
            payload[i]=pkt_data[idx++];
        if(udp_chksum!=16'h0000 || tcp_chksum!=16'h0000)
            check_L4_chksum();
        if(idx!=pkt_len)
            $display("Parser_IPv4: there are %0d padding bytes",pkt_len-idx);
    endfunction

    function void check_L3_chksum();
        bit[15:0] sum;
        sum=cal_chksum(L3_header);
        if(sum!=0)
        begin
            `uvm_error("Parser_IPv4","Layer3 Checksum Error")
            foreach(L3_header[i]) $write("%2h ",L3_header[i]);
            $write("\n");
        end
    endfunction

    function void check_L4_chksum();
        bit[15:0] sum;
        load_pseudo_header();//payload_len must be loaded
        sum=cal_L4_chksum(pseudo_header);//L4_header,payload must be loaded
        if(sum!=16'h0000)
            `uvm_error("Parser_IPv4","Layer4 Checksum Error")
    endfunction

    function bit[31:0] fcs_cal();
        bit[31:0] crc;
        bit[7:0]  idx;
        crc=32'hffffffff;
        for(int i=0;i<pkt_len;i++)
        begin
            idx=crc ^ pkt_data[i];
            crc=(crc>>8) ^ crc_reverse_table[idx];
        end
        crc=~crc;
        return crc;
    endfunction

    function void insert_fcs();
        this.fcs=fcs_cal();
        pkt_data={pkt_data,this.fcs[7:0],this.fcs[15:8],this.fcs[23:16],this.fcs[31:24]};
        pkt_len+=4;
    endfunction

    function void load_sn(bit[15:0] i_sn);
        if(payload.size<12)
            `uvm_fatal("PATTERN ERROR","payload size should not be less than 12")
        {payload[0],payload[1],payload[2],payload[3]}  = SIGN_PATTERN0;
        {payload[4],payload[5],payload[6],payload[7]}  = {16'h0000,i_sn};
        {payload[8],payload[9],payload[10],payload[11]}= SIGN_PATTERN1;
        this.sn=i_sn;
    endfunction

    function bit get_sn();
        bit match;
        if({payload[0],payload[1],payload[2],payload[3]}  == SIGN_PATTERN0 && {payload[8],payload[9],payload[10],payload[11]} == SIGN_PATTERN1)
        begin
            match=1;
            this.sn={payload[6],payload[7]};
        end
        else
            match=0;
        return match;
    endfunction

    function eth_pkt_item gen_arp_reply(bit[47:0] reply_mac);
        bit rand_ok;
        eth_pkt_item arp_reply_pkt;
        arp_reply_pkt=eth_pkt_item::type_id::create("arp_reply_pkt");
        rand_ok=arp_reply_pkt.randomize() with{
            L2_type     == ARP;
            arp_opcode  == 16'h0002;//reply
            vlan_on     == 1'b0;
            is_8021CB   == 1'b0;
            dst_mac     == this.src_mac;
            src_mac     == reply_mac;
            arp_smac    == reply_mac;
            arp_sip     == this.arp_dip;
            arp_dmac    == this.arp_smac;
            arp_dip     == this.arp_sip;
            };
        arp_reply_pkt.pkt_pack();
        return arp_reply_pkt;
    endfunction
    
    function void print_header();
        $display("The Ethernet Header is:");
        print_L2_header();
        print_L3_header();
        print_L4_header();
        $display("****************************************************************");
    endfunction

    function void print_pkt();
        int print_bytes;
        //if(pkt_len<64)
            print_bytes=pkt_len;
        //else
        //    print_bytes=64;
        $display("The Ethernet Length=%0d, and Data is:",pkt_len);
        for(int i=0;i<print_bytes;i++)
        begin
            $write("%2h ",pkt_data[i]);
            if((i+1)%32==0 || i==print_bytes-1) $write("\n");
            else if((i+1)%8==0) $write(" - ");
        end
        $display("****************************************************************");
    endfunction

    function void save_pkt(string file_name);
        integer file_handle;
        file_handle=$fopen(file_name,"a");
        for(int i=0;i<pkt_len;i++)
        begin
            if(i%32==0)
            begin
                if(i>0)
                    $fwrite(file_handle,"\n");
                $fwrite(file_handle,"%6h ",i);
            end
            $fwrite(file_handle,"%2h ",pkt_data[i]);
        end
        $fwrite(file_handle,"\n");
        $fclose(file_handle);
    endfunction



endclass
