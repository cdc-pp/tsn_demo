typedef enum {IPV4,IPV6,L3_NONE} def_L3_type;
parameter IPV4_HEADER_LENGTH=20;
parameter IPV6_HEADER_LENGTH=40;

class eth_L3_item extends eth_L4_item;

    rand def_L3_type    L3_type;

    rand bit[3:0]       ipv4_ver;
    rand bit[3:0]       ipv4_ihl;
    rand bit[5:0]       ipv4_dscp;//Type of service, differentiated services code point
    rand bit[1:0]       ipv4_ecn;//explicit congestion notification,RFC 3168
    rand bit[15:0]      ipv4_len;//ip header + payload
    rand bit[15:0]      ipv4_id;
    rand bit[2:0]       ipv4_flags;//2: Rsvd, 1: Dont Fragment, 0: More Fragment
    rand bit[12:0]      ipv4_frag_offset;//unit: 8bytes
    rand bit[7:0]       ipv4_ttl;
    rand bit[7:0]       ipv4_protocol;
    rand bit[15:0]      ipv4_chksum;//checksum for ip header
    rand bit[31:0]      ipv4_src_ip;
    rand bit[31:0]      ipv4_dst_ip;

    rand bit[3:0]       ipv6_ver;
    rand bit[7:0]       ipv6_traffic_class;
    rand bit[19:0]      ipv6_flow_label;
    rand bit[15:0]      ipv6_payload_len;
    rand bit[7:0]       ipv6_next_header;
    rand bit[7:0]       ipv6_hop_limit;
    rand bit[127:0]     ipv6_src_ip;
    rand bit[127:0]     ipv6_dst_ip;

    bit[7:0]            L3_header[];
    bit[7:0]            pseudo_header[];

    `uvm_object_utils_begin(eth_L3_item)
        `uvm_field_enum(def_L3_type,L3_type,UVM_DEFAULT)
        `uvm_field_int(ipv4_ver,UVM_DEFAULT)
        `uvm_field_int(ipv4_ihl,UVM_DEFAULT)
        `uvm_field_int(ipv4_dscp,UVM_DEFAULT)
        `uvm_field_int(ipv4_ecn,UVM_DEFAULT)
        `uvm_field_int(ipv4_len,UVM_DEFAULT)
        `uvm_field_int(ipv4_id,UVM_DEFAULT)
        `uvm_field_int(ipv4_flags,UVM_DEFAULT)
        `uvm_field_int(ipv4_frag_offset,UVM_DEFAULT)
        `uvm_field_int(ipv4_ttl,UVM_DEFAULT)
        `uvm_field_int(ipv4_protocol,UVM_DEFAULT)
        `uvm_field_int(ipv4_chksum,UVM_DEFAULT)
        `uvm_field_int(ipv4_src_ip,UVM_DEFAULT)
        `uvm_field_int(ipv4_dst_ip,UVM_DEFAULT)
        `uvm_field_int(ipv6_ver,UVM_DEFAULT)
        `uvm_field_int(ipv6_traffic_class,UVM_DEFAULT)
        `uvm_field_int(ipv6_flow_label,UVM_DEFAULT)
        `uvm_field_int(ipv6_payload_len,UVM_DEFAULT)
        `uvm_field_int(ipv6_next_header,UVM_DEFAULT)
        `uvm_field_int(ipv6_hop_limit,UVM_DEFAULT)
        `uvm_field_int(ipv6_src_ip,UVM_DEFAULT)
        `uvm_field_int(ipv6_dst_ip,UVM_DEFAULT)
        `uvm_field_array_int(L3_header,UVM_DEFAULT)
        `uvm_field_array_int(pseudo_header,UVM_DEFAULT)
    `uvm_object_utils_end

    constraint L3_c{
        ipv4_ver==4'h4;
        ipv4_ihl==4'h5;
        ipv4_flags==3'b000;
        ipv4_frag_offset==13'h0;
        ipv6_ver==4'h6;
        ipv4_chksum==16'h0;

        //if(L4_type==TCP)
        //    ipv4_len==IPV4_HEADER_LENGTH+TCP_HEADER_LENGTH+payload_len;
        //else if(L4_type==UDP)
        //    ipv4_len==IPV4_HEADER_LENGTH+UDP_HEADER_LENGTH+payload_len;
        //else if(L4_type==ICMP)
        //    ipv4_len==IPV4_HEADER_LENGTH+ICMP_HEADER_LENGTH+payload_len;
        //else//L4_NONE
        //    ipv4_len==IPV4_HEADER_LENGTH+payload_len;
        }


    function new(string name="eth_L3_item");
        super.new(name);
    endfunction

    function void load_pseudo_header();
        if(L3_type==IPV4)
        begin
            pseudo_header=new[12];//sip+dip+8'h00+ip_protocol(0x11 or 0x06)+layer4_len
            {pseudo_header[0],pseudo_header[1]}=ipv4_src_ip[31:16];
            {pseudo_header[2],pseudo_header[3]}=ipv4_src_ip[15:0];
            {pseudo_header[4],pseudo_header[5]}=ipv4_dst_ip[31:16];
            {pseudo_header[6],pseudo_header[7]}=ipv4_dst_ip[15:0];
            {pseudo_header[8],pseudo_header[9]}={8'h00,ipv4_protocol};
            if(L4_type==UDP)
                {pseudo_header[10],pseudo_header[11]}=UDP_HEADER_LENGTH+payload_len;
            if(L4_type==TCP)
                {pseudo_header[10],pseudo_header[11]}=TCP_HEADER_LENGTH+payload_len;
            if(L4_type==ICMP)
                {pseudo_header[10],pseudo_header[11]}=ICMP_HEADER_LENGTH+payload_len;
        end
        else
            `uvm_fatal("Layer3 Header",$sformatf("L3_type=%s is not supported!",L3_type.name))
    endfunction
    
    function int L3_header_pack();
        int L3_header_len;
        bit[127:0] sip,dip;
        case(L3_type)
            IPV4:
            begin
                L3_header_len=IPV4_HEADER_LENGTH;
                L3_header=new[L3_header_len];
                if(L4_type==TCP)
                    ipv4_len=IPV4_HEADER_LENGTH+TCP_HEADER_LENGTH+payload_len;
                else if(L4_type==UDP)
                    ipv4_len=IPV4_HEADER_LENGTH+UDP_HEADER_LENGTH+payload_len;
                else if(L4_type==ICMP)
                    ipv4_len=IPV4_HEADER_LENGTH+ICMP_HEADER_LENGTH+payload_len;
                else//L4_NONE
                    ipv4_len=IPV4_HEADER_LENGTH+payload_len;
                {L3_header[0],L3_header[1]}={ipv4_ver,ipv4_ihl,ipv4_dscp,ipv4_ecn};
                {L3_header[2],L3_header[3]}=ipv4_len;
                {L3_header[4],L3_header[5]}=ipv4_id;
                {L3_header[6],L3_header[7]}={ipv4_flags,ipv4_frag_offset};
                {L3_header[8],L3_header[9]}={ipv4_ttl,ipv4_protocol};
                {L3_header[10],L3_header[11]}=16'h0;//ipv4_chksum;
                {L3_header[12],L3_header[13]}=ipv4_src_ip[31:16];
                {L3_header[14],L3_header[15]}=ipv4_src_ip[15:0];
                {L3_header[16],L3_header[17]}=ipv4_dst_ip[31:16];
                {L3_header[18],L3_header[19]}=ipv4_dst_ip[15:0];
                ipv4_chksum=cal_chksum(L3_header);
                {L3_header[10],L3_header[11]}=ipv4_chksum;
                if(0)//turn on if need
                begin
                    bit[15:0] chksum_test;
                    chksum_test=cal_chksum(L3_header);
                    $display("IPv4 Header Checksum Test: the sum=%4h",chksum_test);//chksum_test should be 16'h0000
                end
            end
            IPV6:
            begin
                L3_header_len=IPV6_HEADER_LENGTH;
                L3_header=new[L3_header_len];
                {L3_header[0],L3_header[1]}={ipv6_ver,ipv6_traffic_class,ipv6_flow_label[19:16]};
                {L3_header[2],L3_header[3]}=ipv6_flow_label[15:0];
                {L3_header[4],L3_header[5]}=ipv6_payload_len;
                {L3_header[6],L3_header[7]}={ipv6_next_header,ipv6_hop_limit};
                sip=ipv6_src_ip;
                dip=ipv6_dst_ip;
                for(int i=8;i<24;i++)
                begin
                    L3_header[i]=sip[127:120];
                    sip=sip<<8;
                end
                for(int i=24;i<40;i++)
                begin
                    L3_header[i]=dip[127:120];
                    dip=dip<<8;
                end
            end
            L3_NONE:
                L3_header_len=0;
        endcase
        return L3_header_len;
    endfunction

    function void L3_header_unpack();
        if(L3_header.size==0)
            `uvm_fatal("Layer3 Header","L3 Header is null")
        {ipv4_ver,ipv4_ihl,ipv4_dscp,ipv4_ecn}={L3_header[0],L3_header[1]}  ;
        ipv4_len                              ={L3_header[2],L3_header[3]}  ;
        ipv4_id                               ={L3_header[4],L3_header[5]}  ;
        {ipv4_flags,ipv4_frag_offset}         ={L3_header[6],L3_header[7]}  ;
        {ipv4_ttl,ipv4_protocol}              ={L3_header[8],L3_header[9]}  ;
        ipv4_chksum                           ={L3_header[10],L3_header[11]};
        ipv4_src_ip[31:16]                    ={L3_header[12],L3_header[13]};
        ipv4_src_ip[15:0]                     ={L3_header[14],L3_header[15]};
        ipv4_dst_ip[31:16]                    ={L3_header[16],L3_header[17]};
        ipv4_dst_ip[15:0]                     ={L3_header[18],L3_header[19]};
        case(ipv4_protocol)
            L3_UDP_PROTOCOL:
                L4_type=UDP;
            L3_TCP_PROTOCOL:
                L4_type=TCP;
            L3_ICMPV4_PROTOCOL,L3_ICMPV6_PROTOCOL:
                L4_type=ICMP;
            L3_IGMPV4_PROTOCOL:
                L4_type=IGMP;
            default:
                `uvm_fatal("Layer3 Header","Unknown ipv4_protocol!")
        endcase
    endfunction
    
    function void compare_fragment_ip_header(eth_pkt_item pkt);
        if(this.ipv4_ver!=pkt.ipv4_ver)
            `uvm_error("IP Fragment Header Check",$sformatf("IP Version Error, EXP=%h, ACT=%h",this.ipv4_ver,pkt.ipv4_ver))
        if(this.ipv4_ihl!=pkt.ipv4_ihl)
            `uvm_error("IP Fragment Header Check",$sformatf("IP IHL Error, EXP=%h, ACT=%h",this.ipv4_ihl,pkt.ipv4_ihl))
        if(this.ipv4_dscp!=pkt.ipv4_dscp)
            `uvm_error("IP Fragment Header Check",$sformatf("IP Dscp Error, EXP=%h, ACT=%h",this.ipv4_dscp,pkt.ipv4_dscp))
        if(this.ipv4_ecn!=pkt.ipv4_ecn)
            `uvm_error("IP Fragment Header Check",$sformatf("IP ECN Error, EXP=%h, ACT=%h",this.ipv4_ecn,pkt.ipv4_ecn))
        if(this.ipv4_id!=pkt.ipv4_id)
            `uvm_error("IP Fragment Header Check",$sformatf("IP ID Error, EXP=%h, ACT=%h",this.ipv4_id,pkt.ipv4_id))
        if(this.ipv4_ttl!=pkt.ipv4_ttl)
            `uvm_error("IP Fragment Header Check",$sformatf("IP TTL Error, EXP=%h, ACT=%h",this.ipv4_ttl,pkt.ipv4_ttl))
        if(this.ipv4_protocol!=pkt.ipv4_protocol)
            `uvm_error("IP Fragment Header Check",$sformatf("IP Protocol Error, EXP=%h, ACT=%h",this.ipv4_protocol,pkt.ipv4_protocol))
        if(this.ipv4_src_ip!=pkt.ipv4_src_ip)
            `uvm_error("IP Fragment Header Check",$sformatf("IP SIP Error, EXP=%h, ACT=%h",this.ipv4_src_ip,pkt.ipv4_src_ip))
        if(this.ipv4_dst_ip!=pkt.ipv4_dst_ip)
            `uvm_error("IP Fragment Header Check",$sformatf("IP DIP Error, EXP=%h, ACT=%h",this.ipv4_dst_ip,pkt.ipv4_dst_ip))
    endfunction

    function void print_L3_header();
        $write("L3 Type=%s,",L3_type.name);
        if(L3_type==IPV4)
            $write("IP-Protocol=0x%2h, IP-ID=0x%4h, IP-Flag=3'b%3b, IP-Frag-Offset=%0d, IP-Length=%0d, IP-DSCP=%2h, SIP=0x%8h, DIP=0x%8h, IP-CheckSum=0x%4h\n",ipv4_protocol,ipv4_id,ipv4_flags,ipv4_frag_offset,ipv4_len,ipv4_dscp,ipv4_src_ip,ipv4_dst_ip,ipv4_chksum);
        if(L3_type==IPV6)
            $write("IPv6-next-header=%2h.\n",ipv6_next_header);
    endfunction
    
endclass
