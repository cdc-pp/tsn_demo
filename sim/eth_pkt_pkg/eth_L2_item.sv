typedef enum {ARP,IP,AVTP,PTP,AUTH,MAC_CTL} def_L2_type;
class eth_L2_item extends eth_L3_item;

    rand bit[47:0]  dst_mac;
    rand bit[47:0]  src_mac;

    rand def_L2_type L2_type;

    rand bit        vlan_on;
    rand bit        is_8021CB;

    rand bit[15:0]  vlan_type;
    rand bit[2:0]   vlan_pri;
    rand bit        vlan_cfi;//0 means mac is regular
    rand bit[11:0]  vlan_id;

    rand bit[15:0]  R_tag;//802.1CB, Frame Replication and Elimination for Reliability
    rand bit[15:0]  R_seq_number;

    rand bit[15:0]  eth_type;

    rand bit[15:0]  arp_hard_type;//Ethernet:1
    rand bit[15:0]  arp_protocol;//IPv4: 0x0800
    rand bit[7:0]   arp_hard_size;//6 Bytes Mac Address
    rand bit[7:0]   arp_protocol_size;//4 Bytes IPv4 Address
    rand bit[15:0]  arp_opcode;//Req:1, Reply:2
    rand bit[47:0]  arp_smac;
    rand bit[31:0]  arp_sip;
    rand bit[47:0]  arp_dmac;
    rand bit[31:0]  arp_dip;

    rand bit[7:0]   pfc_en;
    rand bit[15:0]  pfc_time[];

    rand bit[7:0]   avtp_subtype;
    rand bit        avtp_sv;
    rand bit[2:0]   avtp_ver;
    rand bit        avtp_mr;
    rand bit[1:0]   avtp_rsv1;
    rand bit        avtp_tv;
    rand bit[7:0]   avtp_seq_num;
    rand bit[6:0]   avtp_rsv2;
    rand bit        avtp_tu;
    rand bit[63:0]  avtp_stream_id;
    rand bit[31:0]  avtp_timestamp;
    rand bit[15:0]  avtp_active_pixels;
    rand bit[15:0]  avtp_total_lines;
    rand bit[15:0]  avtp_stream_data_len;
    rand bit        avtp_ap;
    rand bit        avtp_r;
    rand bit        avtp_f;
    rand bit        avtp_ef;
    rand bit[3:0]   avtp_evt;
    rand bit        avtp_pd;
    rand bit        avtp_i;
    rand bit[5:0]   avtp_rsv3;
    rand bit[7:0]   avtp_raw_rsv1;
    rand bit[3:0]   avtp_raw_pixel_depth;
    rand bit[3:0]   avtp_raw_pixel_format;
    rand bit[7:0]   avtp_raw_frame_rate;
    rand bit[3:0]   avtp_raw_colorspace;
    rand bit[3:0]   avtp_raw_num_lines;
    rand bit[7:0]   avtp_raw_rsv2;
    rand bit[7:0]   avtp_raw_i_seq_num;
    rand bit[15:0]  avtp_raw_line_number;

    bit[31:0]       fcs;

    bit[7:0]        L2_header[];
    bit[7:0]        arp_data[];
    bit[7:0]        pfc_data[];
    bit[7:0]        avtp_header[];

    `uvm_object_utils_begin(eth_L2_item)
        `uvm_field_int(dst_mac,UVM_DEFAULT)
        `uvm_field_int(src_mac,UVM_DEFAULT)
        `uvm_field_enum(def_L2_type,L2_type,UVM_DEFAULT)
        `uvm_field_int(vlan_on,UVM_DEFAULT)
        `uvm_field_int(is_8021CB,UVM_DEFAULT)
        `uvm_field_int(vlan_type,UVM_DEFAULT)
        `uvm_field_int(vlan_pri,UVM_DEFAULT)
        `uvm_field_int(vlan_cfi,UVM_DEFAULT)
        `uvm_field_int(vlan_id,UVM_DEFAULT)
        `uvm_field_int(R_tag,UVM_DEFAULT)
        `uvm_field_int(R_seq_number,UVM_DEFAULT)
        `uvm_field_int(eth_type,UVM_DEFAULT)
        `uvm_field_int(arp_hard_type,UVM_DEFAULT)
        `uvm_field_int(arp_protocol,UVM_DEFAULT)
        `uvm_field_int(arp_hard_size,UVM_DEFAULT)
        `uvm_field_int(arp_protocol_size,UVM_DEFAULT)
        `uvm_field_int(arp_opcode,UVM_DEFAULT)
        `uvm_field_int(arp_smac,UVM_DEFAULT)
        `uvm_field_int(arp_sip,UVM_DEFAULT)
        `uvm_field_int(arp_dmac,UVM_DEFAULT)
        `uvm_field_int(arp_dip,UVM_DEFAULT)
        `uvm_field_int(avtp_subtype,UVM_DEFAULT)
        `uvm_field_int(avtp_sv,UVM_DEFAULT)
        `uvm_field_int(avtp_ver,UVM_DEFAULT)
        `uvm_field_int(avtp_mr,UVM_DEFAULT)
        `uvm_field_int(avtp_rsv1,UVM_DEFAULT)
        `uvm_field_int(avtp_tv,UVM_DEFAULT)
        `uvm_field_int(avtp_seq_num,UVM_DEFAULT)
        `uvm_field_int(avtp_rsv2,UVM_DEFAULT)
        `uvm_field_int(avtp_tu,UVM_DEFAULT)
        `uvm_field_int(avtp_stream_id,UVM_DEFAULT)
        `uvm_field_int(avtp_timestamp,UVM_DEFAULT)
        `uvm_field_int(avtp_active_pixels,UVM_DEFAULT)
        `uvm_field_int(avtp_total_lines,UVM_DEFAULT)
        `uvm_field_int(avtp_stream_data_len,UVM_DEFAULT)
        `uvm_field_int(avtp_ap,UVM_DEFAULT)
        `uvm_field_int(avtp_r,UVM_DEFAULT)
        `uvm_field_int(avtp_f,UVM_DEFAULT)
        `uvm_field_int(avtp_ef,UVM_DEFAULT)
        `uvm_field_int(avtp_evt,UVM_DEFAULT)
        `uvm_field_int(avtp_pd,UVM_DEFAULT)
        `uvm_field_int(avtp_i,UVM_DEFAULT)
        `uvm_field_int(avtp_rsv3,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_rsv1,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_pixel_depth,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_pixel_format,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_frame_rate,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_colorspace,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_num_lines,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_rsv2,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_i_seq_num,UVM_DEFAULT)
        `uvm_field_int(avtp_raw_line_number,UVM_DEFAULT)
        `uvm_field_int(fcs,UVM_DEFAULT)
        `uvm_field_array_int(L2_header,UVM_DEFAULT)
        `uvm_field_array_int(arp_data,UVM_DEFAULT)
        `uvm_field_array_int(avtp_header,UVM_DEFAULT)
    `uvm_object_utils_end

    constraint L2_c{
        R_tag==R_TAG_FLAG;
        vlan_type==VLAN_FLAG;
        vlan_cfi==1'b0;
        payload.size==payload_len;

        if(L2_type==ARP)
            payload_len==0;
        else
            payload_len inside{[1:65535]};

        if(L2_type==ARP){
            arp_hard_type==1;
            arp_protocol==ETH_TYPE_IPV4;
            arp_opcode inside{16'h1,16'h2};
            arp_hard_size==6;
            arp_protocol_size==4;
        }

        pfc_time.size==8;

        L2_type==ARP        -> eth_type==ETH_TYPE_ARP;
        L2_type==AVTP       -> eth_type==ETH_TYPE_AVTP;
        L2_type==AUTH       -> eth_type==ETH_TYPE_AUTH;
        L2_type==PTP        -> eth_type==ETH_TYPE_PTP;
        L2_type==MAC_CTL    -> eth_type==ETH_TYPE_MAC_CTL;
        L3_type==IPV4       -> eth_type==ETH_TYPE_IPV4;
        L3_type==IPV6       -> eth_type==ETH_TYPE_IPV6;
            
        } 

//Some Ethernet Type defines:
//0x0000-0x05dc,    IEEE 802.3 length
//0x0101-0x01ff,    Trial
//0x0800,           ipv4
//0x0806,           ARP
//0x0808,           Frame Relay ARP
//0x809b,           Ether Talk
//0x86dd,           IPv6
//0x880b,           PPP, Point-to-Point Protocol
//0x8847,           Unicast MPLS, Multi-protocol Label Switching
//0x8848,           Multicast MPLS

    function new(string name="");
        super.new(name);
    endfunction

    function int L2_header_pack();
        int L2_header_len,idx;
        bit[47:0] mac_addr;
        L2_header_len=14;//DMAC + SMAC + Eth_type;
        if(vlan_on)
            L2_header_len+=4;//Vlan
        if(is_8021CB)
            L2_header_len+=6;//tag(2B) + rsvd(2B) + seq_num(2B)
        L2_header=new[L2_header_len];
        mac_addr=dst_mac;
        for(idx=0;idx<6;idx++)
        begin
            L2_header[idx]=mac_addr[47:40];
            mac_addr=mac_addr<<8;
        end
        mac_addr=src_mac;
        for(idx=6;idx<12;idx++)
        begin
            L2_header[idx]=mac_addr[47:40];
            mac_addr=mac_addr<<8;
        end
        if(vlan_on)
        begin
            {L2_header[idx],L2_header[idx+1],L2_header[idx+2],L2_header[idx+3]}={vlan_type,vlan_pri,vlan_cfi,vlan_id};
            idx+=4;
        end
        if(is_8021CB)
        begin
            {L2_header[idx],L2_header[idx+1]}=R_tag;
            {L2_header[idx+2],L2_header[idx+3]}=16'h0000;
            {L2_header[idx+4],L2_header[idx+5]}=R_seq_number;
            idx+=6;
        end
        {L2_header[idx],L2_header[idx+1]}=eth_type;
        idx+=2;
        if(idx!=L2_header_len)
            `uvm_fatal("Layer2 Header","L2_header_pack L2_len is wrong!")
        return idx;
    endfunction

    function void L2_header_unpack();
        int idx;
        for(int i=0;i<6;i++)
        begin
            dst_mac=dst_mac<<8;
            dst_mac[7:0]=L2_header[idx++];
        end
        for(int i=0;i<6;i++)
        begin
            src_mac=src_mac<<8;
            src_mac[7:0]=L2_header[idx++];
        end
        if(vlan_on)
        begin
            vlan_type={L2_header[idx],L2_header[idx+1]};
            idx+=2;
            {vlan_pri,vlan_cfi,vlan_id}={L2_header[idx],L2_header[idx+1]};
            idx+=2;
        end
        if(is_8021CB)
        begin
            R_tag={L2_header[idx],L2_header[idx+1]};
            idx+=4;//skip the 16bits resvd
            R_seq_number={L2_header[idx],L2_header[idx+1]};
            idx+=2;
        end
        eth_type={L2_header[idx],L2_header[idx+1]};
        idx+=2;
    endfunction

    function void pfc_pack();
        int idx;
        pfc_data=new[PFC_DATA_LENGTH];
        {pfc_data[idx],pfc_data[idx+1]}={8'h00,pfc_en};
        idx+=2;
        for(int i=0;i<8;i++)
        begin
            {pfc_data[idx],pfc_data[idx+1]}=pfc_time[i];
            idx+=2;
        end
    endfunction

    function void arp_pack();
        int idx;
        bit[47:0] mac_addr;
        bit[31:0] ipv4_addr;
        arp_data=new[ARP_DATA_LENGTH];
        {arp_data[idx],arp_data[idx+1]}=arp_hard_type;
        idx+=2;
        {arp_data[idx],arp_data[idx+1]}=arp_protocol;
        idx+=2;
        {arp_data[idx],arp_data[idx+1]}={arp_hard_size,arp_protocol_size};
        idx+=2;
        {arp_data[idx],arp_data[idx+1]}=arp_opcode;
        idx+=2;
        mac_addr=arp_smac;
        for(int i=0;i<6;i++)
        begin
            arp_data[idx++]=mac_addr[47:40];
            mac_addr=mac_addr<<8;
        end
        ipv4_addr=arp_sip;
        for(int i=0;i<4;i++)
        begin
            arp_data[idx++]=ipv4_addr[31:24];
            ipv4_addr=ipv4_addr<<8;
        end
        mac_addr=arp_dmac;
        for(int i=0;i<6;i++)
        begin
            arp_data[idx++]=mac_addr[47:40];
            mac_addr=mac_addr<<8;
        end
        ipv4_addr=arp_dip;
        for(int i=0;i<4;i++)
        begin
            arp_data[idx++]=ipv4_addr[31:24];
            ipv4_addr=ipv4_addr<<8;
        end
    endfunction

    function void arp_unpack();
        int idx;
        arp_hard_type={arp_data[idx],arp_data[idx+1]};
        idx+=2;
        arp_protocol={arp_data[idx],arp_data[idx+1]};
        idx+=2;
        {arp_hard_size,arp_protocol_size}={arp_data[idx],arp_data[idx+1]};
        idx+=2;
        arp_opcode={arp_data[idx],arp_data[idx+1]};
        idx+=2;
        for(int i=0;i<6;i++)
        begin
            arp_smac=arp_smac<<8;
            arp_smac[7:0]=arp_data[idx++];
        end
        for(int i=0;i<4;i++)
        begin
            arp_sip=arp_sip<<8;
            arp_sip[7:0]=arp_data[idx++];
        end
        for(int i=0;i<6;i++)
        begin
            arp_dmac=arp_dmac<<8;
            arp_dmac[7:0]=arp_data[idx++];
        end
        for(int i=0;i<4;i++)
        begin
            arp_dip=arp_dip<<8;
            arp_dip[7:0]=arp_data[idx++];
        end
        print_arp_data();
        if(arp_hard_type!=1)
            `uvm_error("ARP Data Check",$sformatf("arp_hard_type=0x%h, is Error!",arp_hard_type))
        if(arp_protocol!=16'h0800)
            `uvm_error("ARP Data Check",$sformatf("arp_protocol=0x%h, is Error!",arp_protocol))
        if(arp_hard_size!=6)
            `uvm_error("ARP Data Check",$sformatf("arp_hard_size=0x%h, is Error!",arp_hard_size))
        if(arp_protocol_size!=4)
            `uvm_error("ARP Data Check",$sformatf("arp_protocol_size=0x%h, is Error!",arp_protocol_size))
    endfunction

    function void pfc_unpack();
        int idx;
        idx=1;
        pfc_en=pfc_data[idx];
        idx++;
        pfc_time=new[8];
        for(int i=0;i<8;i++)
        begin
            pfc_time[i]={pfc_data[idx],pfc_data[idx+1]};
            $display("PFC Priority[%0d] Enable=%b, time=%5d",i, pfc_en[i],pfc_time[i]);
            idx+=2;
        end
    endfunction


    function int avtp_header_pack();
        bit[AVTP_HEADER_LENGTH*8-1:0] avtp_vector;
        avtp_vector={
                            avtp_subtype,
                            avtp_sv,
                            avtp_ver,
                            avtp_mr,
                            avtp_rsv1,
                            avtp_tv,
                            avtp_seq_num,
                            avtp_rsv2,
                            avtp_tu,
                            avtp_stream_id,
                            avtp_timestamp,
                            avtp_active_pixels,
                            avtp_total_lines,
                            avtp_stream_data_len,
                            avtp_ap,
                            avtp_r,
                            avtp_f,
                            avtp_ef,
                            avtp_evt,
                            avtp_pd,
                            avtp_i,
                            avtp_rsv3,
                            avtp_raw_rsv1,
                            avtp_raw_pixel_depth,
                            avtp_raw_pixel_format,
                            avtp_raw_frame_rate,
                            avtp_raw_colorspace,
                            avtp_raw_num_lines,
                            avtp_raw_rsv2,
                            avtp_raw_i_seq_num,
                            avtp_raw_line_number
                            };
        avtp_header=new[AVTP_HEADER_LENGTH];
        for(int i=0;i<AVTP_HEADER_LENGTH;i++)
        begin
            avtp_header[i]=avtp_vector[(AVTP_HEADER_LENGTH*8-1)-:8];
            avtp_vector=avtp_vector<<8;
        end
        return AVTP_HEADER_LENGTH;
    endfunction

    function void avtp_header_unpack();
        bit[AVTP_HEADER_LENGTH*8-1:0] avtp_vector;
        for(int i=0;i<AVTP_HEADER_LENGTH;i++)
        begin
            avtp_vector=avtp_vector<<8;
            avtp_vector[7:0]=avtp_header[i];
        end
        {
        avtp_subtype,
        avtp_sv,
        avtp_ver,
        avtp_mr,
        avtp_rsv1,
        avtp_tv,
        avtp_seq_num,
        avtp_rsv2,
        avtp_tu,
        avtp_stream_id,
        avtp_timestamp,
        avtp_active_pixels,
        avtp_total_lines,
        avtp_stream_data_len,
        avtp_ap,
        avtp_r,
        avtp_f,
        avtp_ef,
        avtp_evt,
        avtp_pd,
        avtp_i,
        avtp_rsv3,
        avtp_raw_rsv1,
        avtp_raw_pixel_depth,
        avtp_raw_pixel_format,
        avtp_raw_frame_rate,
        avtp_raw_colorspace,
        avtp_raw_num_lines,
        avtp_raw_rsv2,
        avtp_raw_i_seq_num,
        avtp_raw_line_number
        }=avtp_vector;

    endfunction


    function void print_L2_header();
        $write("L2 Type=%s, ",L2_type.name);
        $write("dMAC=0x%12h, sMAC=0x%12h, Eth Type=0x%4h, ",dst_mac,src_mac,eth_type);
        if(vlan_on) $write("Vlan type=0x%4h, Vlan Pri=3'b%3b,Vlan CFI=1'b%b, Vlan ID=0x%3h, ",vlan_type,vlan_pri,vlan_cfi,vlan_id);
        if(is_8021CB) $write("R-tag=0x%4h, R-Sequence Number=0x%4h",R_tag,R_seq_number);
        $write("\n");
    endfunction

    function void print_arp_data();
        $display("The ARP Payload is:");
        $display("arp_hard_type     = 0x%h",arp_hard_type);//Ethernet:1
        $display("arp_protocol      = 0x%h",arp_protocol);//IPv4: 0x0800
        $display("arp_hard_size     = 0x%h",arp_hard_size);//6 Bytes Mac Address
        $display("arp_protocol_size = 0x%h",arp_protocol_size);//4 Bytes IPv4 Address
        $display("arp_opcode        = 0x%h",arp_opcode);//Req:1, Reply:2
        $display("arp_smac          = 0x%h",arp_smac);
        $display("arp_sip           = 0x%h",arp_sip);
        $display("arp_dmac          = 0x%h",arp_dmac);
        $display("arp_dip           = 0x%h",arp_dip);
    endfunction

    function void print_avtp_header();
        $display("avtp_subtype=0x%h",           avtp_subtype        );
        $display("avtp_sv=0x%h",                avtp_sv             );
        $display("avtp_ver=0x%h",               avtp_ver            );
        $display("avtp_mr=0x%h",                avtp_mr             );
        $display("avtp_rsv1=0x%h",              avtp_rsv1           );
        $display("avtp_tv=0x%h",                avtp_tv             );
        $display("avtp_seq_num=0x%h",           avtp_seq_num        );
        $display("avtp_rsv2=0x%h",              avtp_rsv2           );
        $display("avtp_tu=0x%h",                avtp_tu             );
        $display("avtp_stream_id=0x%h",         avtp_stream_id      );
        $display("avtp_timestamp=0x%h",         avtp_timestamp      );
        $display("avtp_active_pixels=0x%h",     avtp_active_pixels  );
        $display("avtp_total_lines=0x%h",       avtp_total_lines    );
        $display("avtp_stream_data_len=0x%h",   avtp_stream_data_len);
        $display("avtp_ap=0x%h",                avtp_ap             );
        $display("avtp_r=0x%h",                 avtp_r              );
        $display("avtp_f=0x%h",                 avtp_f              );
        $display("avtp_ef=0x%h",                avtp_ef             );
        $display("avtp_evt=0x%h",               avtp_evt            );
        $display("avtp_pd=0x%h",                avtp_pd             );
        $display("avtp_i=0x%h",                 avtp_i              );
        $display("avtp_rsv3=0x%h",              avtp_rsv3           );
        $display("avtp_raw_rsv1=0x%h",          avtp_raw_rsv1       );
        $display("avtp_raw_pixel_depth=0x%h",   avtp_raw_pixel_depth);
        $display("avtp_raw_pixel_format=0x%h",  avtp_raw_pixel_format);
        $display("avtp_raw_frame_rate=0x%h",    avtp_raw_frame_rate );
        $display("avtp_raw_colorspace=0x%h",    avtp_raw_colorspace );
        $display("avtp_raw_num_lines=0x%h",     avtp_raw_num_lines  );
        $display("avtp_raw_rsv2=0x%h",          avtp_raw_rsv2       );
        $display("avtp_raw_i_seq_num=0x%h",     avtp_raw_i_seq_num  );
        $display("avtp_raw_line_number=0x%h",   avtp_raw_line_number);
    endfunction
endclass
